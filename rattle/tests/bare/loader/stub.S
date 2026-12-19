/* SPDX-License-Identifier: Apache-2.0

   A loader for QEMU's -kernel, which starts it in 32-bit protected mode as Multiboot says. It maps the
   first GiB, enters long mode, copies the image to 2 MiB over memory that it has dirtied, and jumps to
   the image's first byte with a stack that ends at 4 MiB and a number in rdi. */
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
    mov $0x1234abcd, %edi
    mov $0x200000, %eax
    jmp *%rax
.align 8
gdt: .quad 0, 0x00af9a000000ffff, 0x00af92000000ffff
gdtr: .word 23
      .long gdt
kernel: .incbin "image.bin"
kernel_end:
.section .bss
.align 4096
pml4: .skip 4096
pdpt: .skip 4096
pd: .skip 4096
