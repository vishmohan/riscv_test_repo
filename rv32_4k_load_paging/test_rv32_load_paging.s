    #========================================================
    #testname: test_rv32_load_paging.s
    #Demonstrates an dside tablewalk with a 4k page
    #-----------------------------
    #instruction    va        pa
    #-----------------------------
    #load      0x01002000    0x80002000
    #store     0x01002000    0x80002000
    #=========================================================
    .option norvc


    .equ INSTR_ACCESS_FAULT, 1
    .equ LD_ACCESS_FAULT,    5
    .equ ST_ACCESS_FAULT,    7

    .equ BIT_MSTATUS_MPP_HI, 12
    .equ BIT_MSTATUS_MPP_LO, 11

    #=================================================
    #switch to supervisor mode
    #target pc is specified in the input "reg"
    #=================================================
    .macro switch_to_supervisor_mode reg

        csrr t0, mstatus
        bclri t0, t0, BIT_MSTATUS_MPP_HI
        bseti t0, t0, BIT_MSTATUS_MPP_LO
        csrw mstatus, t0   #mstatus.MPP = 01 (supervisor mode)
        csrw mepc, \reg    #update mepc with the target
        mret

    .endm


    #machine mode code begins here
    .section .text
       .global _start
       _start:
        li  t0, 0xaced     #t0 --> x5 register 

        #set up exception handler
        la  t1, _handler
        ori t1, t1, 1    #mtvec.MODE = 01 (vectored)
        csrw mtvec, t1     
        
        #clear medeleg csr
        csrw medeleg, x0    

        #=========================================
        #read original values
        #disable pmpcfg0 first
        #=========================================
        csrr t4, pmpaddr0
        csrw pmpaddr0, zero 
        csrr t5, pmpcfg0
        csrw pmpcfg0, zero #now pmpaddr0 is disabled
        
        #set up pmpaddr15 base = 0x80000000, size = 1g, r=1,w=1,x=1
        #init_pmp_napot_rv64 15, 0x80000000, 30 , 0x7  

        #rv32 pmp initialization
        li   t4, 1
        slli t4, t4, 31 #t4 = 0x80000000 (base)
        li   t5, 1
        slli t5, t5, 30 #t5 = 1G (size)
        srli t4, t4, 2  #base >> 2
        srli t5, t5, 3  #size >> 3
        add  t4, t4, t5 #t4 = (base>>2) + (size>>3)
        addi t4, t4, -1 #t4 = t4 - 1
        csrw pmpaddr0, t4
        li   t5, 0x1f
        csrw pmpcfg0, t5 #pmpcfg0[pm0cfg] = r,w,x A=napot mode

        #=====================
        #set up satp 
        #=====================
        #li t4, 0x83c80003
        li  t4, 0xf       #asid = 0xf
        slli t4, t4, 22   #align asid field to match position in the satp csr
        bseti t4, t4, 31  #mode bit = 1 (sv32 paging)
        li    t5, 0x80003 #t5 = desired ppn
        or    t4, t4, t5  #t4 = mode,asid,ppn at the correct position
        csrw satp, t4     #write satp
        
        #=======================
        #set up virtual address
        #=======================
        li t4, 0x1000
        bseti t4, t4, 22     #t4 = 0x401000
        switch_to_supervisor_mode t4  

        j test_fail         #will not get here

    test_end:
    test_pass:
        la x2, tohost
        li x1, 1            #value[0] = 1 test finished, value[31:1] = 0 = exit_code = pass
        sw x1, (x2)        
        .word 0
    test_fail:
        la x2, tohost
        li x1, 3           #value[0] = 1 test finished, value[31:1] = 1 = exit_code = fail
        sw x1, (x2)        
        .word 0

    .balign 4
    _handler:
        j _handle_exception
        .word 0
        .word 0
        .word 0
        .word 0
    _handle_exception:
        csrr t2, mcause
        csrr t4, mtval
        csrr t3, mepc
    _finish_test:
        j test_end



    #located at 0x80001000
    .section .scode, "ax"
        #do a store to pa = 0x80002000 
        bseti t5, zero, 13 #t5 = 0x2000
        bseti t5, t5, 24   #t5 = 0x1002000        
        li    t6, 0xa5a5a5a5
        sw    t6, (t5)     #mem 0x1002000 contains 0xa5a5a5a5
        lw    t2, (t5)     #load mem 0x1002000 t2 must be 0xa5a5a5a5 
        bne   t2, t6, test_fail #fail if t2 != t6
        ecall

    #located at 0x80002000
    .section .data, "aw"
        .rept 4096
            .byte 1
        .endr


    #root pagetable located at 0x80003000
    .section .pt_l1, "aw"
        .set i,   0
        .rept 1024 
            .if i==1
                .word   0x200000cf #v=1, r=1, w=1, x=1, u=0, ppn=0x80000000 
            .elseif i==4
                .word   0x20001001 #v=1, nonleaf entry, ppn = 0x80004000
            .else
                .word 0
            .endif
            .set i, i+1
        .endr

    #level0 pagetable located at 0x80004000
    .section .pt_l0, "aw"
        .set i, 0
        .rept 1024
            .if i==2
                .word 0x200008cf #v=1, r=1, w=1, x=1, u=0, ppn=0x80002000
            .else
                .word 0  #mark all other leaf pages invalid
            .endif
            .set i, i+1
        .endr

    .balign 8
    .global tohost
    .section  .tohost
    .align 3
    tohost:
    .dword 0

    .global fromhost
    .section  .fromhost
    .align 3
    fromhost:
    .dword 0


