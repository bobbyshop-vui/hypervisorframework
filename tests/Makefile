#
# Makefile — build and run the Hypervisor.framework test suite.
#
# macOS:  builds Hypervisor.framework via scripts/build-framework.sh, then
#         compiles the test against it with -framework Hypervisor.
#         Expect HV_NO_DEVICE: macOS has no /dev/kvm, so this validates the
#         API contract and the link surface only.
#
# Linux:  builds the framework as libHypervisor.so with the KVM backend, and
#         runs the full suite including guest execution against /dev/kvm.
#

ROOT      := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/..)
BUILD     := $(ROOT)/build
TESTSRC   := $(ROOT)/tests/test_hypervisor.c
TESTBIN   := $(BUILD)/test_hypervisor
TESTINC   := -I$(ROOT)/tests

UNAME_S := $(shell uname -s)

ifeq ($(UNAME_S),Darwin)
  FW        := $(BUILD)/Hypervisor.framework
  FW_BIN    := $(FW)/Versions/A/Hypervisor
  CFLAGS    := -std=gnu11 -Wall -Wextra -O1 -g -I$(FW)/Headers $(TESTINC)
  LDFLAGS   := -F$(BUILD) -framework Hypervisor -Wl,-rpath,$(BUILD)
  FW_RULE   := $(FW_BIN)
else
  FW        := $(BUILD)/libHypervisor.so
  CFLAGS    := -std=gnu11 -Wall -Wextra -O1 -g -I$(ROOT)/Hypervisor $(TESTINC)
  LDFLAGS   := -L$(BUILD) -lHypervisor -Wl,-rpath,$(BUILD)
  FW_RULE   := $(FW)
endif

.PHONY: all test framework clean

all: test

framework: $(FW_RULE)

$(FW_BIN):
	$(ROOT)/scripts/build-framework.sh $(BUILD)

$(FW):
	$(ROOT)/scripts/build-framework.sh $(BUILD)

$(TESTBIN): $(TESTSRC) $(FW_RULE)
	@mkdir -p $(BUILD)
	$(CC) $(CFLAGS) -o $@ $< $(LDFLAGS)

test: $(TESTBIN)
	@echo "--- running $(TESTBIN)"
	@$(TESTBIN); status=$$?; \
	 echo "--- exit status: $$status"; \
	 exit $$status

clean:
	rm -rf $(BUILD)
