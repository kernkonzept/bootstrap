/*
 * Copyright (C) 2021, 2024-2025 Kernkonzept GmbH.
 * Author(s): Georg Kotheimer <georg.kotheimer@kernkonzept.com>
 *
 * License: see LICENSE.spdx (in this directory or the directories above)
 */

#include <sys/asm.h>

.section ".text.init", "ax"
.type _start, @function
.globl _start
_start:

  /*
   * A Linux RISC-V Image header (Documentation/arch/riscv/boot-image-header.rst)
   * for boot loaders like U-Boot's booti. They put the image to RAM base +
   * text_offset, which is where bootstrap is linked to. l4image fills in the
   * image size.
   */
.option push
.option norvc
  j 1f                          // code0
  .word 0                       // code1
  .dword BOOTSTRAP_TEXT_OFFSET  // text_offset
  .dword 0                      // image_size, patched by l4image
  .dword 0                      // flags: little endian
  .word 2                       // version 0.2
  .word 0                       // res1
  .dword 0                      // res2
  .ascii "RISCV\0\0\0"          // magic (deprecated)
  .ascii "RSC\x05"              // magic2
  .word 0                       // res3, PE/COFF offset
1:
.option pop

.option push
.option norelax
  la gp, __global_pointer$
.option pop

  // Arguments provided by firmware (OpenSBI)
  // a0: Hart ID
  // a1: Flattened Device Tree

  // Store hartid in tp register
  mv tp, a0

  la t1, _mp_hart_lottery
  li t0, 1
  amoadd.w t1, t0, (t1)

  // First hart continues with bootstrap
  bnez t1, _wait_for_bootstrap

  la sp, crt0_stack_high

#ifdef CONFIG_BID_PIE
  // save arguments
  mv s0, a0
  mv s1, a1

  /* "Calculate" load address... */
  la a0, __ehdr_start

  /* Do relocations */
  call reloc_static_pie

  mv a0, s0
  mv a1, s1
#endif

  tail __main

_wait_for_bootstrap:
  // Other harts wait for bootstrap to finish
  REG_L t0, (mp_launch_boot_kernel)
  beqz t0, _wait_for_bootstrap

  // Continue with next stage
  jr t0


.section ".bss", "aw"

.global crt0_stack_low
  .balign 16
crt0_stack_low:
  .space 8192
  .global crt0_stack_high
crt0_stack_high:


.section ".data", "aw"

.global mp_launch_boot_kernel
  .balign 8
mp_launch_boot_kernel:
  .zero 8

_mp_hart_lottery:
  .zero 4
