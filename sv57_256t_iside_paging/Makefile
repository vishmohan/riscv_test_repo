CROSS = riscv64-unknown-elf
AS    = $(CROSS)-as
LD    = $(CROSS)-ld
OBJCOPY = $(CROSS)-objcopy

FLAGS = rv64gcv_zba_zbb_zbc_zbs_svinval
MABI  = lp64
TGTEMU = elf64lriscv


all: test_sv57_256t_iside_paging.elf

test_sv57_256t_iside_paging.o: test_sv57_256t_iside_paging.s
	$(AS) -march=$(FLAGS) -mabi=$(MABI) -o $@ $<

test_sv57_256t_iside_paging.elf: test_sv57_256t_iside_paging.o test.ld
	$(LD) -T test.ld -m $(TGTEMU) -o $@ test_sv57_256t_iside_paging.o

clean:
	rm -f test_sv57_256t_iside_paging.o test_sv57_256t_iside_paging.elf
