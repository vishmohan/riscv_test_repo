CROSS = riscv64-unknown-elf
AS    = $(CROSS)-as
LD    = $(CROSS)-ld
OBJCOPY = $(CROSS)-objcopy

FLAGS = rv32gcv_zba_zbb_zbc_zbs_svinval
MABI  = ilp32
TGTEMU = elf32lriscv


all: test_sv32_4m_iside_paging.elf

test_sv32_4m_iside_paging.o: test_sv32_4m_iside_paging.s
	$(AS) -march=$(FLAGS) -mabi=$(MABI) -o $@ $<

test_sv32_4m_iside_paging.elf: test_sv32_4m_iside_paging.o test.ld
	$(LD) -T test.ld -m $(TGTEMU) -o $@ test_sv32_4m_iside_paging.o

clean:
	rm -f test_sv32_4m_iside_paging.o test_sv32_4m_iside_paging.elf
