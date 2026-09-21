

CROSS = riscv64-unknown-elf
AS    = $(CROSS)-as
LD    = $(CROSS)-ld
OBJCOPY = $(CROSS)-objcopy

FLAGS = rv64gcv_zba_zbb_zbc_zbs_svinval
MABI  = lp64
TGTEMU = elf64lriscv


all: vsetvli.elf

vsetvli.o: vsetvli.s
	$(AS) -march=$(FLAGS) -mabi=$(MABI) -o $@ $<

vsetvli.elf: vsetvli.o test.ld
	$(LD) -T test.ld -m $(TGTEMU) -o $@ vsetvli.o

clean:
	rm -f vsetvli.o vsetvli.elf
