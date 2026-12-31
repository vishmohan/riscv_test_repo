OUTPUT_ARCH(riscv)
ENTRY(_start)

PHDRS
{
   text_seg PT_LOAD FLAGS(5); /* RX */
   code_seg PT_LOAD FLAGS(5); /* RX */
   data_seg PT_LOAD FLAGS(6); /* RW */
   pt_seg   PT_LOAD FLAGS(6); /* RW */
}


SECTIONS {
  . = 0x80000000;       /* typical start address for bare-metal */
  .text : { *(.text) }   :text_seg
  . = 0x80001000;       
  .scode : { *(.scode) } :code_seg
  . = 0x80002000;       
  .data : { *(.data) }   :data_seg
  . = 0x80003000;       
  .pt_l2 : { *(.pt_l2) } :pt_seg
  . = 0x80004000;       
  .pt_l1 : { *(.pt_l1) } :pt_seg
  . = 0x80005000;       
  .pt_l0 : { *(.pt_l0) } :pt_seg
  .tohost : {*(.tohost)} :pt_seg
  .fromhost : {*(.fromhost)} :pt_seg
  . = ALIGN(0x1000);
  .bss  : { *(.bss)  } :pt_seg
  _end = .;
}
