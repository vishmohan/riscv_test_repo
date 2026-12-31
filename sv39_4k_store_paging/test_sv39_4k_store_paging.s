    #========================================================
    #testname: test_sv39_4k_store_paging.s
    #Demonstrates an iside tablewalk with a 1G page
    #Demonstrates a  load tablewalk with a 2M page
    #Demonstrates a  store tablewalk with a 4k page
    #------------------------------------
    #instruction    va[63:0]                pa
    #-------------------------------------
    #ecall      0xffffffc0_00001000      0x80001000 
    #load       0x00000000_40202000      0x80002000
    #store      0x00000000_40002020      0x80002020
    #=========================================================
    .option norvc


    .equ INSTR_ACCESS_FAULT, 1
    .equ LD_ACCESS_FAULT,    5
    .equ ST_ACCESS_FAULT,    7

    .equ SV39_MODE, 8
    .equ SV48_MODE, 9
    .equ SV57_MODE, 10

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


    #=================================================
    #initialize satp csr 
    #clobbers t0, t1
    #=================================================
    .macro init_satp mode, asid, ppn
        li    t0,  \mode
        slli  t0,   t0, 60 
        li    t1,  \asid
        slli  t1,   t1, 44
        or    t0,   t0, t1
        li    t1,  \ppn
        or    t0,   t0, t1
        csrw  satp, t0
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
        
        #pmp initialization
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

        #==========================
        #set up satp 
        #this macro clobbers t0, t1
        #===========================
        init_satp SV39_MODE, 0xf,0x80003 

        
        #=============================================
        #set up virtual address
        #va[63:39] should be the same as va[38]
        #=============================================
        li t4, 0x1000
        bseti t4, t4, 38     #t4 = 0x00000040_00001000
        slli  t4, t4, 25     #t4 = 0x80000020_00000000
        srai  t4, t4, 25     #t4 = 0xffffffc0_00001000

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
        lui t4,   0x2    #t4 = 0x2000
        bseti t4, t4, 21 #t4 = 0x202000
        bseti t4, t4, 30 #t4 = 0x40202000
        xor   t5, t5, t5
        lw    t5, (t4)   #load from va: 0x40202000 pa : 0x80002000
                         #t5 =  0x00000000_01010101

        bclri t4, t4, 21 #t4 = 0x40002000
        bseti t4, t4, 5  #t4 = 0x40002020
        li    t5, 0x1234aced
        sw    t5, (t4)   #store to va: 0x40002020 pa : 0x80002020 [4k page]
                         #mem[0x80002020] = 0x1234aced

        ecall

    #located at 0x80002000
    .section .data, "aw"
        .rept 4096
            .byte 1
        .endr


    #root pagetable located at 0x80003000
    .section .pt_l2, "aw"
        .set i,   0
        .rept 512
            .if i==256
                .dword   0x200000cf #v=1, r=1, w=1, x=1, u=0, ppn=0x80000000 
            .elseif i==1
                .dword   0x20001001 #v=1, ppn<<12 = 0x80004000
            .else
                .dword 0
            .endif
            .set i, i+1
        .endr

    #l1 pagetable located at 0x80004000
    .section .pt_l1, "aw"
        .set i,   0
        .rept 512
            .if i==1
                .dword 0x200000cf   #v=1, r=1, w=1, x=1, u=0, ppn=0x80000000
            .elseif i==0
                .dword 0x20001401   #v=1, ppn=0x80005000
            .else
                .dword 0
            .endif

            .set i, i+1
        .endr

    #l1 pagetable located at 0x80005000
    .section .pt_l0, "aw"
        .set i,   0
        .rept 512
             .if i==2
                .dword 0x200008cf   #v=1, r=1, w=1, x=1, u=0, ppn=0x80002000
             .else
                .dword 0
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


