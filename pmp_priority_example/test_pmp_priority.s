    #========================================================
    #testname: test_pmp_priority.s

    #pmpaddr0: restrictive permissions for the 4k range
    #data segment -> address 0x80002000 size: 4k (r=1,w=0,x=0)

    #pmpaddr15: generous permissions for the 1G range
    #supervisor code -> address 0x80000000 size: 1G (r=1,w=1,x=1)

    #0. jump to supervisor code segment 0x80001000 -> match pmpaddr15 (ok x=1)
    #1. Load from address: 0x80002000 -> match pmpaddr0 (ok r=1) 
    #2. Store to address: 0x80002000 -> match pmpaddr0 (not ok w=0) --> store access fault 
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

    #=================================================
    # program specified pmp register with base and size
    #=================================================
    .macro init_pmp_napot_rv64 num, base, size, permissions

        li t4, \base
        srli  t6, t4, 2         #shift right address by 2 
        li    t5, 1
        slli  t5, t5, \size     #t5 = 2**size [size=12, then t5=4k]
        srli  t5, t5, 3         #size>>3
        add   t6, t6, t5        #t6 = (base>>2) + (size>>3)
        addi  t6, t6, -1        #t6 = (base>>2) + (size>>3) - 1
        csrw pmpaddr\num, t6    #pmpaddr{num} has base and size info
        li   t3, 0x18           #[4:3] = 3 napot mode
        ori  t3, t3, \permissions #t3[2:0] = permissions t3[4:3] = napot mode 

        #to determine which pmpcfg to write 
        #if pmp_number < 8  then write pmpcfg0
        #if pmp_number >= 8 then write pmpcfg2
        #byte_offset to write = find pmp_number % 8
        li  t6, \num
        li  t5, 8
        remu t6, t6, t5  #t6 = (t6 % 8) which byte offset to write => if pmp15 then t6=7
        slli  t6, t6, 3  #bit position corresponding to the byte position => if pmp15 then t6=56
        sll   t3, t3, t6 #permission bits shifted to the right position
        .if \num > 7
            csrr t6, pmpcfg2
            not  t5, t3      #mask to preserve other bits of pmpcfg2
            and  t6, t6, t5  #t6 = t6 & t5 --> clears the nonzero bits of t3 in t6 while preserving other bits
            or   t6, t6, t3 
            csrw pmpcfg2, t6
        .else
            csrr t6, pmpcfg0
            not  t5, t3      #mask to preserve other bits of pmpcfg0
            and  t6, t6, t5  #t6 = t6 & t5 --> clears the nonzero bits of t3 in t6 while preserving other bits
            or   t6, t6, t3 
            csrw pmpcfg0, t6
        .endif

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
        

        #set up pmpaddr0 base = 0x80002000, size = 4k, r=1,w=0,x=0
        init_pmp_napot_rv64 0, 0x80002000, 12 , 0x1  

        #set up pmpaddr15 base = 0x80000000, size = 1g, r=1,w=1,x=1
        init_pmp_napot_rv64 15, 0x80000000, 30 , 0x7  
        
        li t4, 0x80001000
        switch_to_supervisor_mode t4  

        j test_fail         #will not get here

    test_end:
    test_pass:
        la x2, tohost
        li x1, 1            #value[0] = 1 test finished, value[63:1] = 0 = exit_code = pass
        sd x1, (x2)        
        .word 0
    test_fail:
        la x2, tohost
        li x1, 3           #value[0] = 1 test finished, value[63:1] = 1 = exit_code = fail
        sd x1, (x2)        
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
        li   t4, ST_ACCESS_FAULT
        beq  t2, t4, _finish_test
        csrr t4, mtval
        csrr t3, mepc
        addi t3, t3, 4
        mret
    _finish_test:
        j test_end

    #located at 0x80001000
    .section .scode, "ax"
        li  t5, 0x80002000 #address will match pmpaddr0
        ld  t6, (t5)  #okay r=1
        addi t6, t6, 1
        sw  t6, (t5)  #not okay store_access_fault w=0
        


    #located at 0x80002000
    .section .data, "aw"
        .rept 4096
            .byte 1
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


