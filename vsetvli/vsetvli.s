#==================================
#Example for VSETVL
#three forms of vsetvl:
#1:
#vsetvl rd, rs1, rs2 
#2:
#vsetvli rd, rs1, vtypei 
#3:
#vsetivli rd, uimm, vtypei 
#==================================

.equ BIT_MSTATUS_VS_LO,  9
.equ BIT_MSTATUS_VS_HI, 10 

    .option norvc

    #machine mode code begins here
    .section .text
       .global _start
       _start:
        li  t0, 0xaced     #t0 --> x5 register 

        #set up exception handler
        la  t1, _handler
        csrw mtvec, t1     #t1 --> x6
        
        #clear medeleg csr
        csrw medeleg, x0    

        #set up mstatus.vs (vector status)
        #10:9 = 2'b01 initial
        bseti t2, t0, BIT_MSTATUS_VS_LO
        csrrs t2, mstatus, t2

        #read vlen csr
        csrr    s2, vlenb #s2 = vlen/8


        #format 1 rs1=avl, rs2=vtype
        li      t0, 17     #avl = 17
        li      t1, 0x3    #lmul = 2:0, sew=5:3 vta=6 vma=7 
        slli    t1, t1, 6  #sew=e8, lmul=1, vta=vma=1
        vsetvl  t2, t0, t1 #t2 = 16 [if vlen=128]

        #format 2 rs1=avl, vtypei
        li      t0, 32
        vsetvli t2, t0, e32, m2, ta, ma #t2 = 8 [lmul=2, vlen=128,sew=32]

        #format 3 uimm,vtypei
        li      t0, 16
        vsetivli t2, 0x8, e64, m1, ta, ma #t2 = 2



        j test_pass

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
        csrr t2, mcause
        csrr t3, mepc
        j test_end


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

    .section .data
    data_begin:
    .set idata, 1
    .rept 32
        .byte idata
        .set idata, idata+1
    .endr

    mask_begin:
    .set mask, 0
    .rept 256
        .byte mask
        .set mask, mask+1
    .endr

    #indices to load from the data array above
    indices_begin:
    .set index, 0
    .rept 16
        .byte index
        .set index, index+2
    .endr
    



