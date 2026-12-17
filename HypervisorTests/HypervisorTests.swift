//
//  HypervisorTests.swift
//  HypervisorTests
//
//  Exercises the Hypervisor.framework C API through the module interface, so
//  `xcodebuild test` validates the framework the same way a VMM would use it.
//
//  On macOS there is no /dev/kvm, so the VM-creating tests assert the
//  documented HV_NO_DEVICE contract instead of claiming a hypervisor exists.
//  On Linux (with the KVM backend built) the same tests create a real VM.
//

import XCTest
import Hypervisor

enum Backend {
    case available
    case unavailable(hv_return_t)
}

/// Probe for a usable backend by attempting VM creation and immediately
/// releasing it. Callers that need a live VM must create their own.
func probeBackend() -> Backend {
    let rc = hv_vm_create(nil)
    if rc == HV_SUCCESS {
        _ = hv_vm_destroy()
        return .available
    }
    return .unavailable(rc)
}

final class ParameterValidationTests: XCTestCase {

    func testMaxVcpuCountRejectsNull() {
        XCTAssertEqual(hv_vm_get_max_vcpu_count(nil), HV_BAD_ARGUMENT)
    }

    func testConfigAccessorsRejectNull() {
        XCTAssertEqual(hv_vm_config_get_max_ipa_size(nil), HV_BAD_ARGUMENT)
        XCTAssertEqual(hv_vm_config_get_default_ipa_size(nil), HV_BAD_ARGUMENT)
        XCTAssertEqual(hv_vm_config_get_default_ipa_granule(nil), HV_BAD_ARGUMENT)
    }

    func testGicParameterAccessorsRejectNull() {
        XCTAssertEqual(hv_gic_get_distributor_size(nil), HV_BAD_ARGUMENT)
        XCTAssertEqual(hv_gic_get_distributor_base_alignment(nil), HV_BAD_ARGUMENT)
        XCTAssertEqual(hv_gic_get_redistributor_region_size(nil), HV_BAD_ARGUMENT)
        XCTAssertEqual(hv_gic_get_msi_region_size(nil), HV_BAD_ARGUMENT)
        XCTAssertEqual(hv_gic_get_spi_interrupt_range(nil, nil), HV_BAD_ARGUMENT)
    }

    func testVmOperationsBeforeCreateAreRejected() {
        // No VM has been created in this process yet.
        var page = [UInt8](repeating: 0, count: 4096)
        let rc = page.withUnsafeMutableBytes { buf -> hv_return_t in
            hv_vm_map(buf.baseAddress, 0x1000, 4096, HV_MEMORY_READ | HV_MEMORY_WRITE)
        }
        XCTAssertEqual(rc, HV_BAD_ARGUMENT)
        XCTAssertEqual(hv_vm_unmap(0x1000, 4096), HV_BAD_ARGUMENT)
        XCTAssertEqual(hv_vm_protect(0x1000, 4096, HV_MEMORY_READ), HV_BAD_ARGUMENT)
        XCTAssertEqual(hv_vm_destroy(), HV_BAD_ARGUMENT)
    }

    func testRegisterAccessWithoutVcpuIsRejected() {
        var value: UInt64 = 0
        XCTAssertEqual(hv_vcpu_get_reg(0, HV_REG_X0, &value), HV_BAD_ARGUMENT)
        XCTAssertEqual(hv_vcpu_set_reg(0, HV_REG_X0, 1), HV_BAD_ARGUMENT)
        XCTAssertEqual(hv_vcpu_run(0), HV_BAD_ARGUMENT)
        XCTAssertEqual(hv_vcpu_destroy(0), HV_BAD_ARGUMENT)
    }
}

final class ConfigurationTests: XCTestCase {

    func testVmConfigIpaSizeRoundTrip() {
        guard let cfg = hv_vm_config_create() else {
            return XCTFail("hv_vm_config_create returned nil")
        }
        defer {
            hv_vm_config_release(cfg)
            hv_vm_config_release(cfg)
        }
        hv_vm_config_retain(cfg)

        var bits: UInt32 = 0
        XCTAssertEqual(hv_vm_config_get_max_ipa_size(&bits), HV_SUCCESS)
        XCTAssertGreaterThanOrEqual(bits, 32)
        XCTAssertLessThanOrEqual(bits, 48)

        XCTAssertEqual(hv_vm_config_set_ipa_size(cfg, 40), HV_SUCCESS)
        XCTAssertEqual(hv_vm_config_get_ipa_size(cfg, &bits), HV_SUCCESS)
        XCTAssertEqual(bits, 40)

        // Out of range must be refused.
        XCTAssertEqual(hv_vm_config_set_ipa_size(cfg, 12), HV_BAD_ARGUMENT)
        XCTAssertEqual(hv_vm_config_set_ipa_size(cfg, 99), HV_BAD_ARGUMENT)
    }

    func testIpaGranuleRoundTrip() {
        guard let cfg = hv_vm_config_create() else {
            return XCTFail("hv_vm_config_create returned nil")
        }
        defer { hv_vm_config_release(cfg) }

        var granule: hv_ipa_granule_t = HV_IPA_GRANULE_4KB
        XCTAssertEqual(hv_vm_config_set_ipa_granule(cfg, HV_IPA_GRANULE_64KB), HV_SUCCESS)
        XCTAssertEqual(hv_vm_config_get_ipa_granule(cfg, &granule), HV_SUCCESS)
        XCTAssertEqual(granule, HV_IPA_GRANULE_64KB)
    }

    func testVcpuConfigRejectsOutOfRangeFeatureReg() {
        guard let cfg = hv_vcpu_config_create() else {
            return XCTFail("hv_vcpu_config_create returned nil")
        }
        defer { hv_vcpu_config_release(cfg) }

        var value: UInt64 = 0
        XCTAssertEqual(hv_vcpu_config_get_feature_reg(cfg, HV_FEATURE_REG_MAX, &value),
                       HV_BAD_ARGUMENT)
    }
}

final class GicParameterTests: XCTestCase {

    func testPublishedGeometryIsSane() {
        var size = 0
        XCTAssertEqual(hv_gic_get_distributor_size(&size), HV_SUCCESS)
        XCTAssertGreaterThan(size, 0)

        XCTAssertEqual(hv_gic_get_redistributor_size(&size), HV_SUCCESS)
        XCTAssertGreaterThan(size, 0)

        var base: UInt32 = 0
        var count: UInt32 = 0
        XCTAssertEqual(hv_gic_get_spi_interrupt_range(&base, &count), HV_SUCCESS)
        XCTAssertEqual(base, 32)
        XCTAssertGreaterThan(count, 0)
    }

    func testWellKnownIntids() {
        var intid: UInt32 = 0
        XCTAssertEqual(hv_gic_get_intid(HV_GIC_INT_EL1_VIRTUAL_TIMER, &intid), HV_SUCCESS)
        XCTAssertEqual(intid, 27)
        XCTAssertEqual(hv_gic_get_intid(HV_GIC_INT_EL1_PHYSICAL_TIMER, &intid), HV_SUCCESS)
        XCTAssertEqual(intid, 30)
    }
}

final class VmLifecycleTests: XCTestCase {

    func testCreateReportsNoDeviceWithoutHypervisor() throws {
        let backend = probeBackend()

        switch backend {
        case .available:
            // A real backend is present; nothing to assert about absence.
            break
        case .unavailable(let rc):
            #if os(macOS)
            // macOS has no /dev/kvm: absence must be reported honestly.
            XCTAssertEqual(rc, HV_NO_DEVICE,
                           "expected HV_NO_DEVICE on macOS, got 0x\(String(rc, radix: 16))")
            #endif
        }
    }

    func testFullVmLifecycleWhenBackendAvailable() throws {
        guard case .available = probeBackend() else {
            throw XCTSkip("no hypervisor backend on this host (no /dev/kvm)")
        }

        XCTAssertEqual(hv_vm_create(nil), HV_SUCCESS)
        defer { _ = hv_vm_destroy() }

        // A second VM in the same process is a conflict.
        XCTAssertEqual(hv_vm_create(nil), HV_BUSY)

        var maxVcpus: UInt32 = 0
        XCTAssertEqual(hv_vm_get_max_vcpu_count(&maxVcpus), HV_SUCCESS)
        XCTAssertGreaterThan(maxVcpus, 0)

        // Allocate and map guest RAM.
        var mem: UnsafeMutableRawPointer?
        XCTAssertEqual(hv_vm_allocate(&mem, 1 << 20, hv_allocate_flags_t(HV_ALLOCATE_DEFAULT)),
                       HV_SUCCESS)
        let base = try XCTUnwrap(mem)
        defer { _ = hv_vm_deallocate(base, 1 << 20) }

        let ipa: hv_ipa_t = 0x4000_0000
        XCTAssertEqual(hv_vm_map(base, ipa, 1 << 20,
                                 HV_MEMORY_READ | HV_MEMORY_WRITE | HV_MEMORY_EXEC),
                       HV_SUCCESS)

        // Unaligned arguments are refused.
        XCTAssertEqual(hv_vm_map(base, ipa, (1 << 20) + 1,
                                 HV_MEMORY_READ | HV_MEMORY_WRITE),
                       HV_BAD_ARGUMENT)

        XCTAssertEqual(hv_vm_unmap(ipa, 1 << 20), HV_SUCCESS)
        XCTAssertEqual(hv_vm_unmap(ipa, 1 << 20), HV_BAD_ARGUMENT)
    }
}
