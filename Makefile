# Makefile for bas2bbc / bbc2bas
#
# Dual build:
#   make                      macOS native (default)
#   make esp32s3              ESP32-S3 (Xtensa)
#   make esp32p4              ESP32-P4 (RISC-V)
#   make clean

# ── Directories ──────────────────────────────────────────────────────
SDK_DIR := ../agon-lite-v/sdk
INC_DIR := ../agon-lite-v/components/mos_api/include

# ── Source files ─────────────────────────────────────────────────────
COMMON_SRC   = bbc_tokenize.c bbc_detokenize.c
BAS2BBC_SRC  = bas2bbc.c $(COMMON_SRC)
BBC2BAS_SRC  = bbc2bas.c $(COMMON_SRC)

# ══════════════════════════════════════════════════════════════════════
# Host build (macOS native)
# ══════════════════════════════════════════════════════════════════════
HOST_CC = cc
HOST_CFLAGS = -Os -Wall -Wextra -std=c11

.PHONY: all host esp32s3 esp32p4 install clean

all: host

host: bas2bbc bbc2bas

bas2bbc: $(BAS2BBC_SRC) bbc_tokens.h
	$(HOST_CC) $(HOST_CFLAGS) -o $@ $(BAS2BBC_SRC)

bbc2bas: $(BBC2BAS_SRC) bbc_tokens.h
	$(HOST_CC) $(HOST_CFLAGS) -o $@ $(BBC2BAS_SRC)

# ══════════════════════════════════════════════════════════════════════
# ESP32-MOS builds — recursive make with TARGET variable
#
#   make esp32s3              → bas2bbc.bin + bbc2bas.bin (Xtensa)
#   make esp32p4              → bas2bbc.bin + bbc2bas.bin (RISC-V)
# ══════════════════════════════════════════════════════════════════════

esp32s3:
	$(MAKE) TARGET=esp32s3 _esp32_bins

esp32p4:
	$(MAKE) TARGET=esp32p4 _esp32_bins

# ── Internal: toolchain selection based on TARGET ────────────────────

ifeq ($(TARGET),esp32p4)
  # ESP32-P4: RISC-V RV32IMAFC
  ESP_CC      = riscv32-esp-elf-gcc
  ESP_AS      = riscv32-esp-elf-gcc
  ESP_OBJCOPY = riscv32-esp-elf-objcopy
  ARCH_FLAGS  = -march=rv32imafc -mabi=ilp32f
  MOS_EXEC_BASE = 0x48000000
  MOS_DBUS_BASE = 0x48000000
  LIBGCC_DIR = $(dir $(shell $(ESP_CC) $(ARCH_FLAGS) -print-libgcc-file-name))
  LIBC_DIR   = $(dir $(shell $(ESP_CC) $(ARCH_FLAGS) -print-file-name=libc.a))
  ESP_LIBGCC  = -L$(LIBGCC_DIR) -L$(LIBC_DIR) -lc -lgcc
else ifeq ($(TARGET),esp32s3)
  # ESP32-S3: Xtensa LX7
  ESP_CC      = xtensa-esp-elf-gcc
  ESP_AS      = xtensa-esp-elf-gcc
  ESP_OBJCOPY = xtensa-esp-elf-objcopy
  XTENSA_DYNCONFIG_SO = xtensa_esp32s3.so
  XTENSA_LIB_DIR      = $(dir $(shell which xtensa-esp-elf-gcc))../lib
  ARCH_FLAGS  = -mdynconfig=$(XTENSA_DYNCONFIG_SO) -mlongcalls -mtext-section-literals
  MOS_EXEC_BASE = 0x420E0000
  MOS_DBUS_BASE = 0x3C0E0000
  LIBGCC_DIR = $(dir $(shell $(ESP_CC) -mdynconfig=$(XTENSA_DYNCONFIG_SO) -print-libgcc-file-name))
  LIBC_DIR   = $(dir $(shell $(ESP_CC) -mdynconfig=$(XTENSA_DYNCONFIG_SO) -print-file-name=libc.a))
  ESP_LIBGCC  = -L$(LIBGCC_DIR) -L$(LIBC_DIR) -lc -lgcc
  export DYLD_LIBRARY_PATH := $(dir $(shell which xtensa-esp-elf-gcc 2>/dev/null))../lib$(if $(DYLD_LIBRARY_PATH),:$(DYLD_LIBRARY_PATH))
endif

ESP_CFLAGS = \
    $(ARCH_FLAGS) \
    -Os -std=c11 -nostdlib -ffreestanding -fno-builtin \
    -Wall -Wextra \
    -DESP32_MOS \
    -I$(INC_DIR)

ESP_ASFLAGS = $(ARCH_FLAGS) -nostdlib

ESP_LDFLAGS = \
    -T$(SDK_DIR)/mos_user.ld \
    -Wl,--defsym,MOS_EXEC_BASE=$(MOS_EXEC_BASE) \
    -Wl,--defsym,MOS_DBUS_BASE=$(MOS_DBUS_BASE) \
    -nostdlib \
    -Wl,--gc-sections

VECTOR_OBJ = mos_vector.$(TARGET).o

.PHONY: _esp32_bins
_esp32_bins: bas2bbc.$(TARGET).bin bbc2bas.$(TARGET).bin

$(VECTOR_OBJ): $(SDK_DIR)/mos_vector.S
	$(ESP_AS) $(ESP_ASFLAGS) -c -o $@ $<

bas2bbc.$(TARGET).elf: $(BAS2BBC_SRC) bbc_tokens.h $(VECTOR_OBJ)
	$(ESP_CC) $(ESP_CFLAGS) $(ESP_LDFLAGS) -Wl,-Map,bas2bbc.$(TARGET).map \
	    -o $@ $(VECTOR_OBJ) $(BAS2BBC_SRC) $(ESP_LIBGCC)

bbc2bas.$(TARGET).elf: $(BBC2BAS_SRC) bbc_tokens.h $(VECTOR_OBJ)
	$(ESP_CC) $(ESP_CFLAGS) $(ESP_LDFLAGS) -Wl,-Map,bbc2bas.$(TARGET).map \
	    -o $@ $(VECTOR_OBJ) $(BBC2BAS_SRC) $(ESP_LIBGCC)

%.bin: %.elf
	$(ESP_OBJCOPY) -O binary $< $@
	@echo "  → $@ ($$(wc -c < $@) bytes)"

# ══════════════════════════════════════════════════════════════════════
# Install — copy .bin to ../agon-lite-v/data/<target>/ for flash_data.sh
# ══════════════════════════════════════════════════════════════════════
DATA_DIR := ../agon-lite-v/data

install: esp32s3 esp32p4
	@mkdir -p $(DATA_DIR)/esp32s3 $(DATA_DIR)/esp32p4
	@cp bas2bbc.esp32s3.bin $(DATA_DIR)/esp32s3/bas2bbc.bin && echo "  → $(DATA_DIR)/esp32s3/bas2bbc.bin"
	@cp bbc2bas.esp32s3.bin $(DATA_DIR)/esp32s3/bbc2bas.bin && echo "  → $(DATA_DIR)/esp32s3/bbc2bas.bin"
	@cp bas2bbc.esp32p4.bin $(DATA_DIR)/esp32p4/bas2bbc.bin && echo "  → $(DATA_DIR)/esp32p4/bas2bbc.bin"
	@cp bbc2bas.esp32p4.bin $(DATA_DIR)/esp32p4/bbc2bas.bin && echo "  → $(DATA_DIR)/esp32p4/bbc2bas.bin"

# ══════════════════════════════════════════════════════════════════════
# Clean
# ══════════════════════════════════════════════════════════════════════
clean:
	rm -f bas2bbc bbc2bas *.elf *.bin *.map *.o
