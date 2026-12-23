CROSS = riscv64-unknown-elf
AS    = $(CROSS)-as
LD    = $(CROSS)-ld
OBJCOPY = $(CROSS)-objcopy

FLAGS = rv32gcv_zba_zbb_zbc_zbs_svinval
MABI  = ilp32
TGTEMU = elf32lriscv


all: test_rv32_load_paging.elf

test_rv32_load_paging.o: test_rv32_load_paging.s
	$(AS) -march=$(FLAGS) -mabi=$(MABI) -o $@ $<

test_rv32_load_paging.elf: test_rv32_load_paging.o test.ld
	$(LD) -T test.ld -m $(TGTEMU) -o $@ test_rv32_load_paging.o

clean:
	rm -f test_rv32_load_paging.o test_rv32_load_paging.elf
