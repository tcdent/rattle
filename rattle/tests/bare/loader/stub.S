/* SPDX-License-Identifier: Apache-2.0

   A loader for QEMU's -kernel, which starts it in 32-bit protected mode as Multiboot says. It maps the
   first GiB, enters long mode, copies the image to 2 MiB over memory that it has dirtied, and jumps to
   the image's first byte with a stack that ends at 4 MiB and a number in rdi. With LAUNCH_SIZE, it passes
   a value of 13 bytes instead, or with LAUNCH_VALUE the file value.bin, says that it has that size, and leaves DF and MXCSR as no program wants them. With INTERRUPTED,
   an interrupt arrives after each of the image's instructions, and `taken` counts them. With CALLED, the
   stack ends that many bytes lower, as a call leaves it 8 lower. SET_CR0, SET_DR7 and SET_EFER are bits to set in
   those registers. */
.code32
.section .text
.globl _start
.align 4
.long 0x1BADB002, 0, -(0x1BADB002)
_start:
    cli
    mov $pd, %edi
    xor %ecx, %ecx
1:  mov %ecx, %eax
    shl $21, %eax
    or $0x83, %eax
    mov %eax, (%edi,%ecx,8)
    movl $0, 4(%edi,%ecx,8)
    inc %ecx
    cmp $512, %ecx
    jne 1b
    movl $pd + 3, pdpt
    movl $pdpt + 3, pml4
    mov $pml4, %eax
    mov %eax, %cr3
    mov %cr4, %eax
    or $0x20, %eax
    mov %eax, %cr4
    mov $0xC0000080, %ecx
    rdmsr
    or $0x100, %eax
    wrmsr
    mov %cr0, %eax
    or $0x80000001, %eax
    mov %eax, %cr0
    lgdt gdtr
    ljmp $8, $long
.code64
long:
    /* Garbage where the image's zeros will be, to show that the start code clears them. */
    mov $0x200000, %edi
    mov $0x1f0000, %ecx
    mov $0xcc, %al
    rep stosb
    mov $kernel, %esi
    mov $0x200000, %edi
    mov $kernel_end - kernel, %ecx
    rep movsb
    mov $0x400000, %esp
#ifdef CALLED
    sub $CALLED, %esp
#endif
#ifdef LAUNCH_SIZE
    /* A value, at an odd address outside the image, and a pattern below the stack pointer. */
    mov $0x3fff00, %edi
    mov $0x100, %ecx
    mov $0xcc, %al
    rep stosb
    mov $value, %esi
    mov $0x3e0001, %edi
    mov $value_end - value, %ecx
    rep movsb
    mov $0x3e0001, %edi
    mov $LAUNCH_SIZE, %esi
    /* Floats that are rounded up, which takes CR4.OSFXSR, and string instructions that count down. */
    mov %cr4, %rax
    or $0x200, %eax
    mov %rax, %cr4
    mov $rounds_up, %eax
    ldmxcsr (%rax)
    std
    /* The value again, in the two registers where Microsoft's convention has the first arguments. */
    mov $value, %eax
    mov (%rax), %rcx
    mov 8(%rax), %rdx
#else
    mov $0x1234abcd, %edi
#endif
#ifdef INTERRUPTED
    /* The trap flag makes a debug exception after each instruction, on the stack that is then in use. The
       gate names no other, and it arrives with interrupts off too. */
    push %rdi
    mov $handler, %eax
    mov $idt + 16, %edi
    mov %ax, (%rdi)
    movw $8, 2(%rdi)
    movw $0x8e00, 4(%rdi)
    shr $16, %eax
    mov %ax, 6(%rdi)
    movq $0, 8(%rdi)
    mov $idtr, %eax
    lidt (%rax)
    pop %rdi
    pushfq
    orl $0x100, (%rsp)
    popfq
#endif
#ifdef SET_CR0
    mov %cr0, %rax
    or $SET_CR0, %rax
    mov %rax, %cr0
#endif
#ifdef SET_DR7
    mov %dr7, %rax
    or $SET_DR7, %rax
    mov %rax, %dr7
#endif
#ifdef SET_EFER
    mov $0xC0000080, %ecx
    rdmsr
    or $SET_EFER, %eax
    wrmsr
#endif
    mov $0x200000, %eax
    jmp *%rax
/* Fills the 256 bytes below what it uses itself, and keeps every register. */
handler:
    push %rax
    push %rcx
    push %rdi
    mov %rsp, %rdi
    sub $256, %rdi
    mov $32, %ecx
    mov $0x5a5a5a5a, %eax
1:  mov %rax, (%rdi)
    add $8, %rdi
    dec %ecx
    jnz 1b
    mov $taken, %eax
    incq (%rax)
    pop %rdi
    pop %rcx
    pop %rax
    iretq
.align 8
idtr: .word 4095
      .long idt
      .long 0
.align 8
gdt: .quad 0, 0x00af9a000000ffff, 0x00af92000000ffff
gdtr: .word 23
      .long gdt
rounds_up: .long 0x5f80
#ifdef LAUNCH_VALUE
value: .incbin "value.bin"
#else
value: .ascii "launch value!"
#endif
value_end:
kernel: .incbin "image.bin"
kernel_end:
.section .bss
.align 4096
pml4: .skip 4096
pdpt: .skip 4096
pd: .skip 4096
idt: .skip 4096
.globl taken
taken: .skip 8
