;
; JR-IDE Project
; - (c) 2012 Michael Brutman

;
; JR-IDE option ROM BIOS for the IBM PCjr, 2012-08-29, or 2012-11-12 with
; BIOS_20121112 defined
;
; Made from the released images (PC/XT IDE controller BIOS v0.11 lineage),
; which it reassembles to.
;
; JR-IDE hardware used (offsets in the ROM segment):
;   3A00h-3BFFh  IDE data window: 8-bit accesses, even byte latches the word
;   3C00h-3C07h  IDE command block (CS0) registers
;   3E00h-3FFFh  scratch RAM (FDPTs, drive mapping)
; Other I/O: POST display data port 10h; port 80h reads as a short delay.
;
; Known issues carried over from the original:
;   - EDD AH=42h writes the device/head value as the command byte
;   - AH=4Fh/50h index past _int13_table (52 entries)
;   - the AH sector-count > 255 check uses "test ah, 0" (always zero)
;   - last int 13h status is kept at 0:0490h rather than 40:74h
;

.8086

IDE_DATA_WINDOW equ 3a00h               ; data register window (rep movsw)
IDE_REG_BASE    equ 3c00h               ; CS0 register block
IDE_DATA_REG    equ IDE_REG_BASE + 0    ; 16-bit data register (unused here)
IDE_ERROR       equ IDE_REG_BASE + 1    ; error (r) / features (w)
IDE_COUNT       equ IDE_REG_BASE + 2    ; sector count
IDE_SECTOR      equ IDE_REG_BASE + 3    ; sector number / LBA 7:0
IDE_CYL_LO      equ IDE_REG_BASE + 4    ; cylinder low / LBA 15:8
IDE_CYL_HI      equ IDE_REG_BASE + 5    ; cylinder high / LBA 23:16
IDE_DEVHEAD     equ IDE_REG_BASE + 6    ; device/head / LBA 27:24
IDE_STATUS      equ IDE_REG_BASE + 7    ; status (r) / command (w)

FDPT_0          equ 3e00h               ; fixed disk parameter table, drive 80h (int 41h)
FDPT_1          equ 3e20h               ; fixed disk parameter table, drive 81h (int 46h)
DRIVE_MAP_0     equ 3e40h               ; BIOS drive -> IDE unit mapping
DRIVE_MAP_1     equ 3e41h
DRIVE_FLAGS     equ 3e42h
DRIVE_COUNT     equ 3e43h               ; number of IDE drives found

VEC_INT13       equ 13h * 4
VEC_INT19       equ 19h * 4
VEC_INT40       equ 40h * 4             ; original int 13h (floppy) is moved here
VEC_INT41       equ 41h * 4
VEC_INT46       equ 46h * 4

BDA_MEM_SIZE    equ 0413h               ; 0:0413h base memory size (KB)
BDA_0415        equ 0415h               ; 0:0415h (PCjr: total memory size, KB)
HD_LAST_STATUS  equ 0490h               ; 0:0490h last int 13h status

_TEXT segment word public use16 'CODE'

	public _entry

	assume cs:_TEXT, ds:nothing, es:nothing


	org	0

	db	055h
	db	0aah
	db	010h

_entry:
	jmp     _loc_002
	db	10 dup (0)

_sig:
	db	'PCXT IDE', 0
	db	000h

_cfg_1a     db 005h

_cfg_1b     db 001h

_boot_delay db 05ch

_boot_drive_1 db 000h

_boot_drive_2 db 080h

ifdef BIOS_20121112
_boot_drive_3 db 0ffh                   ; not 0: int 18h if the others fail
else
_boot_drive_3 db 000h
endif
	db	32 dup (0)

_msg_banner:
ifdef BIOS_20121112
	db	'PCjr jrIDE BIOS version 2012-11-12 (http://www.brutman.com/PCjr)', 13, 10
	db	'Based on XT-IDE BIOS v0.11 (http://www.vintage-computer.com)', 13, 10
	db	13, 10, 0
else
	db	13, 10, 'http://www.vintage-computer.com', 13, 10, 'PC/XT IDE controller BIOS v0.11 2012-08-29', 0
endif

_msg_installed:
ifdef BIOS_20121112
	db	13, 10, 'BIOS Installed.', 13, 10, 0
else
	db	13, 10, 'BIOS Installed.', 0
endif

_msg_not_installed:
	db	'Not installed.', 0

_msg_drive:
	db	13, 10, 'Drive ', 0

_msg_crlf:
	db	13, 10, 0

ifndef BIOS_20121112
_msg_press_key:
	db	'Press any key to continue', 13, 10, 0
endif

_msg_too_old:
	db	13, 10, 'Error!  This drive is too old to support LBA access.', 13, 10, 0

ifndef BIOS_20121112
_msg_esc_stop:
	db	'Press [ESC] to stop loading', 13, 10, 0
endif

_msg_base_mem:
	db	'Base memory: ', 0

_msg_total_mem:
	db	'  Total memory: ', 0

_loc_002:
	push    bp
	push    es
	push    ds
	push    bx
	push    ax
	push    cs
	pop     es
ifdef BIOS_20121112
	mov     al, 7                   ; POST digits and activity points off
	out     72h, al
endif
	mov     ax, 3
	int     10h
ifdef BIOS_20121112
	lea     bp, ds:_msg_banner
	call    _print_string
endif
	lea     bp, ds:_msg_base_mem
	call    _print_string
	xor     ax, ax
	mov     es, ax
	mov     ax, es:[BDA_MEM_SIZE]
	call    _sub_011
	push    cs
	pop     es
	lea     bp, ds:_msg_total_mem
	call    _print_string
	xor     ax, ax
	mov     es, ax
	mov     ax, 02e0h
	mov     es:[BDA_0415], ax
	call    _sub_011
	push    cs
	pop     es
	lea     bp, ds:_msg_crlf
	call    _print_string
	mov     byte ptr cs:[DRIVE_COUNT], 0
	push    cs
	pop     es
ifndef BIOS_20121112
	lea     bp, ds:_msg_banner
	call    _print_string
endif
	xor     bx, bx
	mov     ds, bx
	cli
	mov     word ptr ds:[VEC_INT19], offset _int19h
	mov     ds:[VEC_INT19+2], cs
	sti
	call    _sub_044
	jb      _loc_003
	lea     bp, ds:_msg_installed
	call    _print_string
	xor     bx, bx
	mov     ds, bx
	mov     byte ptr cs:[DRIVE_MAP_1], 0ffh
	cli
	mov     word ptr ds:[VEC_INT13], offset _int13h
	mov     ds:[VEC_INT13+2], cs
	sti

_loc_003:
	push    cs
	pop     es
	lea     bp, ds:_msg_crlf
	call    _print_string
	pop     ax
	pop     bx
	pop     ds
	pop     es
	pop     bp
	retf

_sub_044 proc near

	push    ax
	push    cx
	push    dx
	push    si
	push    di
	push    es
	push    ds
	push    bp
	mov     dx, 07c0h
	mov     es, dx
	mov     dl, 0
	mov     cx, 2

_loc_006:
	mov     al, dl
	call    _sub_004
	call    _ide_select
	jb      _loc_004
	call    _ide_identify
	jb      _loc_004
	push    di
	push    dx
	mov     dx, 07c0h
	mov     es, dx
	pop     dx
	mov     di, 0
	cli
	call    _ide_read_sector
	sti
	pop     di
	call    _sub_006
	call    _sub_005
	call    _sub_001
	jb      _loc_005
	call    _sub_003
	call    _sub_002
	jmp     _loc_005

_loc_004:
	lea     bp, ds:_msg_not_installed
	push    es
	push    cs
	pop     es
	call    _print_string
	pop     es

_loc_005:
	inc     dl
	loop    _loc_006
	cmp     byte ptr cs:[DRIVE_COUNT], 0
	stc
	jz      _loc_007
	clc

_loc_007:
	pop     bp
	pop     ds
	pop     es
	pop     di
	pop     si
	pop     dx
	pop     cx
	pop     ax
	ret

_sub_044 endp

_sub_001 proc near

	push    es
	push    bp
	push    di
	cmp     dl, 0
	jz      _loc_008
	inc     di

_loc_008:
	test    word ptr es:[062h], 0200h
	clc
	jnz     _loc_009
	push    cs
	pop     es
	lea     bp, ds:_msg_too_old
	call    _print_string
	stc

_loc_009:
	pop     di
	pop     bp
	pop     es
	ret

_sub_001 endp

_sub_002 proc near

	push    ax
	push    di
	push    ds
	mov     ax, 0
	mov     ds, ax
	cmp     byte ptr cs:[DRIVE_COUNT], 2
	jnbe    _loc_010
	mov     di, FDPT_0
	cmp     dl, 1
	jz      _loc_011
	cli
	mov     ds:[VEC_INT41], di
	mov     ds:[VEC_INT41+2], cs
	sti
	jmp     _loc_010

_loc_011:
	mov     di, FDPT_1
	cli
	mov     ds:[VEC_INT46], di
	mov     ds:[VEC_INT46+2], cs
	sti

_loc_010:
	pop     ds
	pop     di
	pop     ax
	ret

_sub_002 endp

_sub_003 proc near

	push    bx
	push    ds
	push    es
	inc     byte ptr cs:[DRIVE_COUNT]
	xor     ax, ax
	mov     ds, ax
	cli
	les     bx, ds:[VEC_INT13]
	mov     ds:[VEC_INT40], bx
	mov     ds:[VEC_INT40+2], es
	sti
	pop     es
	pop     ds
	pop     bx
	ret

_sub_003 endp

_sub_004 proc near

	push    ax
	push    es
	push    bp
	push    cs
	pop     es
	mov     bp, offset _msg_drive
	call    _print_string
	add     al, 30h
	call    _sub_020
	mov     al, 3ah
	call    _sub_020
	pop     bp
	pop     es
	pop     ax
	ret

_sub_004 endp

_sub_005 proc near

	push    si
	push    di
	push    bp
	push    ds
	push    cx
	push    ax
	push    es
	pop     ds
	mov     di, 0200h
	mov     si, 0036h
	mov     cx, 000ah

_loc_012:
	lodsw
	xchg    ah, al
	stosw
	loop    _loc_012
	xor     al, al
	dec     di
	stosb
	mov     bp, 0200h
	call    _print_string
	pop     ax
	pop     cx
	pop     ds
	pop     bp
	pop     di
	pop     si
	ret

_sub_005 endp

_sub_006 proc near

	push    si
	push    di
	push    ax
	push    bx
	push    cx
	push    dx
	push    ds
	push    es
	xor     si, si
	mov     es, si
	mov     si, 07c0h
	mov     ds, si
	mov     si, 0
	mov     di, FDPT_0
	cmp     dl, 0
	jz      _loc_013
	mov     di, FDPT_1

_loc_013:
	test    word ptr ds:[si + 0a6h], 0400h
	jz      _loc_014
	xor     bx, bx
	mov     ax, ds:[si + 0c8h]
	mov     cs:[di + 016h], ax
	or      bx, ax
	mov     ax, ds:[si + 0cah]
	mov     cs:[di + 014h], ax
	or      bx, ax
	mov     ax, ds:[si + 0cch]
	mov     cs:[di + 012h], ax
	or      bx, ax
	mov     ax, ds:[si + 0ceh]
	mov     cs:[di + 010h], ax
	or      bx, ax
	cmp     bx, 0
	jnz     _loc_015

_loc_014:
	mov     ax, ds:[si + 078h]
	mov     cs:[di + 016h], ax
	mov     ax, ds:[si + 07ah]
	mov     cs:[di + 014h], ax

_loc_015:
	mov     ax, ds:[si + 2]
	cmp     ax, 0400h
	jnbe    _loc_016
	jmp     _loc_017

_loc_016:
	mov     cs:[di + 9], ax
	mov     ax, ds:[si + 078h]
	mov     dx, ds:[si + 07ah]
	mov     cx, 003fh
	call    _sub_022
	push    dx
	push    ax
	mov     cx, 0400h
	call    _sub_022
	inc     ax
	mov     byte ptr cs:[di + 2], 0ffh
	cmp     dx, 0
	jnz     _loc_018
	cmp     ax, 080h
	jnbe    _loc_018
	mov     byte ptr cs:[di + 2], 080h
	cmp     ax, 40h
	jnbe    _loc_018
	mov     byte ptr cs:[di + 2], 40h
	cmp     ax, 20h
	jnbe    _loc_018
	mov     byte ptr cs:[di + 2], 20h
	cmp     ax, 10h
	jnbe    _loc_018
	mov     byte ptr cs:[di + 2], 10h

_loc_018:
	pop     ax
	pop     dx
	xor     ch, ch
	mov     cl, cs:[di + 2]
	call    _sub_022
	cmp     ax, 4103h
	jbe     _loc_019
	mov     ax, 4103h

_loc_019:
	mov     cs:[di], ax
	mov     byte ptr cs:[di + 4], 3fh
	mov     byte ptr cs:[di + 00eh], 3fh
	mov     al, ds:[si + 6]
	mov     cs:[di + 00bh], al
	mov     word ptr cs:[di + 5], 0
	mov     byte ptr cs:[di + 7], 0
	mov     byte ptr cs:[di + 8], 0
	mov     word ptr cs:[di + 00ch], 0
	mov     cx, 000fh
	call    _sub_021
	mov     cs:[di + 00fh], al
	mov     byte ptr cs:[di + 3], 0a0h
	jmp     _loc_020

_loc_001:
	mov     byte ptr cs:[di + 3], 089h
	jmp     _loc_020

_loc_017:
	mov     cs:[di], ax
	dec     ax
	mov     cs:[di + 00ch], ax
	mov     al, ds:[si + 6]
	mov     cs:[di + 2], al
	mov     byte ptr cs:[di + 3], 0
	mov     ax, ds:[si + 00ch]
	mov     cs:[di + 00eh], al

_loc_020:
	pop     es
	pop     ds
	pop     dx
	pop     cx
	pop     bx
	pop     ax
	pop     di
	pop     si
	ret

_sub_006 endp

_sub_007 proc near

	push    dx
	push    ds
	xor     dx, dx
	mov     ds, dx
	mov     ds:[HD_LAST_STATUS], ah
	mov     ah, 0
	cmp     ah, ds:[HD_LAST_STATUS]
	mov     ah, ds:[HD_LAST_STATUS]
	pop     ds
	pop     dx
	ret

_sub_007 endp

_int13h proc near

	sti
	test    dl, 080h
	jnz     _loc_021
	call    _sub_009
	int     40h
	call    _sub_009
	retf    2h

_loc_021:
	cmp     ah, 1
	jz      _loc_022
	call    _sub_008

_loc_022:
	push    bp
	pushf
	cld
	cmp     ah, 26h
	jb      _loc_023
	cmp     ah, 41h
	jb      _loc_024
	cmp     ah, 50h
	jnbe    _loc_024
	sub     ah, 1bh

_loc_023:
	xchg    al, ah
	mov     bp, ax
	xchg    al, ah
	and     bp, 0ffh
	shl     bp, 1
	call    word ptr cs:_int13_table[bp]
	popf
	sti
	cmp     bp, 0ffffh
	jz      _loc_025
	call    _sub_007

_loc_025:
	pop     bp
	call    _sub_009
	call    _sub_010
	retf    2h

_loc_024:
	popf
	mov     ah, 1
	call    _sub_007
	pop     bp
	call    _sub_010
	call    _sub_009
	retf    2h

_int13h endp

_int13_table:
	dw      _sub_024                             ; 04a4 -> 0512
	dw      _sub_025                             ; 04a6 -> 0518
	dw      _sub_026                             ; 04a8 -> 0525
	dw      _sub_027                             ; 04aa -> 052d
	dw      _sub_028                             ; 04ac -> 0535
	dw      _sub_029                             ; 04ae -> 050c
	dw      _sub_029                             ; 04b0 -> 050c
	dw      _sub_029                             ; 04b2 -> 050c
	dw      _sub_030                             ; 04b4 -> 0549
	dw      _sub_031                             ; 04b6 -> 058b
	dw      _sub_029                             ; 04b8 -> 050c
	dw      _sub_029                             ; 04ba -> 050c
	dw      _sub_032                             ; 04bc -> 050f
	dw      _sub_033                             ; 04be -> 058e
	dw      _sub_029                             ; 04c0 -> 050c
	dw      _sub_029                             ; 04c2 -> 050c
	dw      _sub_029                             ; 04c4 -> 050c
	dw      _sub_029                             ; 04c6 -> 050c
	dw      _sub_029                             ; 04c8 -> 050c
	dw      _sub_029                             ; 04ca -> 050c
	dw      _sub_029                             ; 04cc -> 050c
	dw      _sub_034                             ; 04ce -> 0592
	dw      _sub_029                             ; 04d0 -> 050c
	dw      _sub_029                             ; 04d2 -> 050c
	dw      _sub_029                             ; 04d4 -> 050c
	dw      _sub_032                             ; 04d6 -> 050f
	dw      _sub_029                             ; 04d8 -> 050c
	dw      _sub_029                             ; 04da -> 050c
	dw      _sub_029                             ; 04dc -> 050c
	dw      _sub_029                             ; 04de -> 050c
	dw      _sub_029                             ; 04e0 -> 050c
	dw      _sub_029                             ; 04e2 -> 050c
	dw      _sub_029                             ; 04e4 -> 050c
	dw      _sub_029                             ; 04e6 -> 050c
	dw      _sub_029                             ; 04e8 -> 050c
	dw      _sub_029                             ; 04ea -> 050c
	dw      _sub_029                             ; 04ec -> 050c
	dw      _sub_035                             ; 04ee -> 05b1
	dw      _sub_036                             ; 04f0 -> 05ce
	dw      _sub_037                             ; 04f2 -> 05e4
	dw      _sub_038                             ; 04f4 -> 05fa
	dw      _sub_039                             ; 04f6 -> 0610
	dw      _sub_029                             ; 04f8 -> 050c
	dw      _sub_029                             ; 04fa -> 050c
	dw      _sub_032                             ; 04fc -> 050f
	dw      _sub_040                             ; 04fe -> 0626
	dw      _sub_029                             ; 0500 -> 050c
	dw      _sub_029                             ; 0502 -> 050c
	dw      _sub_029                             ; 0504 -> 050c
	dw      _sub_029                             ; 0506 -> 050c
	dw      _sub_029                             ; 0508 -> 050c
	dw      _sub_029                             ; 050a -> 050c

_sub_029 proc near

	mov     ah, 1
	ret

_sub_029 endp

_sub_032 proc near

	mov     ah, 0
	ret

_sub_032 endp

_sub_024 proc near

	int     40h
	call    _sub_043
	ret

_sub_024 endp

_sub_025 proc near

	push    dx
	push    ds
	xor     dx, dx
	mov     ds, dx
	mov     ah, ds:[HD_LAST_STATUS]
	pop     ds
	pop     dx
	ret

_sub_025 endp

_sub_026 proc near

	call    _ide_read_chs
	jb      _loc_026
	mov     ah, 0

_loc_026:
	ret

_sub_026 endp

_sub_027 proc near

	call    _sub_042
	jb      _loc_027
	mov     ah, 0

_loc_027:
	ret

_sub_027 endp

_sub_028 proc near

	cmp     al, 0
	jnz     _loc_028
	mov     ah, 080h
	stc
	jmp     _loc_029

_loc_028:
	mov     ah, 5
	call    _ide_verify_chs
	jb      _loc_029
	mov     ah, 0
	clc

_loc_029:
	ret

_sub_028 endp

_sub_030 proc near

	push    ds
	push    di
	xor     di, di
	mov     ds, di
	mov     dh, cs:[DRIVE_COUNT]
	and     dl, 1
	or      byte ptr cs:[DRIVE_FLAGS], 1
	call    _sub_041
	mov     dl, ds:[si + 2]
	mov     cx, ds:[si]
	dec     cx
	cmp     byte ptr ds:[si + 3], 0a0h
	jnz     _loc_030
	cmp     word ptr ds:[si + 9], 3fffh
	jnz     _loc_030
	mov     cx, 3fffh

_loc_030:
	xchg    cl, ch
	ror     cl, 1
	ror     cl, 1
	and     cl, 0c0h
	or      cl, ds:[si + 00eh]
	xchg    dl, dh
	dec     dh
	mov     ah, 0
	pop     di
	pop     ds
	ret

_sub_030 endp

_sub_031 proc near

	mov     ah, 0
	ret

_sub_031 endp

_sub_033 proc near

	call    _sub_043
	ret

_sub_033 endp

_sub_034 proc near

	push    di
	push    ds
	push    ax
	and     dl, 1
	call    _sub_041
	mov     al, ds:[si + 00eh]
	mul     byte ptr ds:[di + 2]
	mov     dx, ds:[si]
	dec     dx
	mul     dx
	mov     cx, ax
	pop     ax
	mov     ah, 3
	mov     bp, 0ffffh
	pop     ds
	pop     di
	ret

_sub_034 endp

_sub_035 proc near

	push    di
	push    ax
	mov     al, dl
	call    _ide_select
	pop     ax
	mov     ah, 080h
	jb      _loc_031
	call    _ide_identify
	jb      _loc_031
	mov     di, bx
	cli
	call    _ide_read_sector
	sti
	clc
	mov     ah, 0

_loc_031:
	pop     di
	ret

_sub_035 endp

_sub_036 proc near

	mov     ah, 1
	cmp     bx, 55aah
	jnz     _loc_032
	mov     ah, 21h
	xor     al, al
	xchg    bl, bh
	mov     cx, 5
	clc
	mov     bp, 0ffffh

_loc_032:
	ret

_sub_036 endp

_sub_037 proc near

	push    dx
	mov     ah, 1
	cmp     byte ptr ds:[si], 10h
	jb      _loc_033
	cmp     byte ptr ds:[si + 1], 0
	jnbe    _loc_033
	and     dl, 7fh
	call    _edd_read

_loc_033:
	pop     dx
	ret

_sub_037 endp

_sub_038 proc near

	push    dx
	mov     ah, 1
	cmp     byte ptr ds:[si], 10h
	jb      _loc_034
	cmp     byte ptr ds:[si + 1], 0
	jnbe    _loc_034
	and     dl, 7fh
	call    _edd_write

_loc_034:
	pop     dx
	ret

_sub_038 endp

_sub_039 proc near

	push    dx
	mov     ah, 1
	cmp     byte ptr ds:[si], 10h
	jb      _loc_035
	cmp     byte ptr ds:[si + 1], 0
	jnbe    _loc_035
	and     dl, 7fh
	clc
	mov     ah, 0

_loc_035:
	pop     dx
	ret

_sub_039 endp

_sub_040 proc near

	push    di
	push    si
	push    ds
	push    es
	push    dx
	push    bx
	and     dl, 1
	push    ds
	push    si
	call    _sub_041
	push    ds
	pop     es
	mov     di, si
	pop     si
	pop     ds
	cmp     byte ptr es:[di + 3], 0a0h
	jz      _loc_036
	mov     bx, es:[di]
	mov     ds:[si + 4], bx
	mov     word ptr ds:[si + 6], 0
	mov     bl, es:[di + 2]
	xor     bh, bh
	mov     ds:[si + 8], bx
	mov     word ptr ds:[si + 00ah], 0
	mov     bl, es:[di + 00eh]
	xor     bh, bh
	mov     ds:[si + 00ch], bx
	mov     word ptr ds:[si + 00eh], 0
	jmp     _loc_037

_loc_036:
	mov     bx, es:[di + 9]
	mov     ds:[si + 4], bx
	mov     word ptr ds:[si + 6], 0
	mov     bl, es:[di + 00bh]
	xor     bh, bh
	mov     ds:[si + 8], bx
	mov     word ptr ds:[si + 00ah], 0
	mov     bl, es:[di + 4]
	xor     bh, bh
	mov     ds:[si + 00ch], bx
	mov     word ptr ds:[si + 00eh], 0

_loc_037:
	mov     bx, es:[di + 016h]
	mov     ds:[si + 010h], bx
	mov     bx, es:[di + 014h]
	mov     ds:[si + 012h], bx
	mov     bx, es:[di + 012h]
	mov     ds:[si + 014h], bx
	mov     bx, es:[di + 010h]
	mov     ds:[si + 016h], bx
	mov     word ptr ds:[si + 018h], 0200h
	mov     word ptr ds:[si + 2], 1
	cmp     word ptr ds:[si], 1ah
	jz      _loc_038
	mov     word ptr ds:[si + 01ah], 0ffffh
	mov     word ptr ds:[si + 01ch], 0ffffh

_loc_038:
	mov     ah, 0
	clc
	pop     bx
	pop     dx
	pop     es
	pop     ds
	pop     si
	pop     di
	ret

_sub_040 endp

_sub_008 proc near

	push    ds
	push    ax
	xor     ax, ax
	mov     ds, ax
	mov     byte ptr ds:[HD_LAST_STATUS], 0
	pop     ax
	pop     ds
	ret

_sub_008 endp

_sub_041 proc near

	push    cs
	pop     ds
	mov     si, FDPT_0
	cmp     dl, 0
	jz      _loc_039
	mov     si, FDPT_1

_loc_039:
	ret

_sub_041 endp

_sub_009 proc near

	push    ds
	push    ax
	pushf
	cmp     byte ptr cs:[DRIVE_MAP_1], 0ffh
	jz      _loc_040
	test    byte ptr cs:[DRIVE_FLAGS], 1
	jnz     _loc_040
	mov     al, cs:[DRIVE_MAP_0]
	cmp     dl, cs:[DRIVE_MAP_1]
	jz      _loc_041
	mov     al, cs:[DRIVE_MAP_1]
	cmp     dl, cs:[DRIVE_MAP_0]
	jnz     _loc_040

_loc_041:
	mov     dl, al

_loc_040:
	popf
	pop     ax
	pop     ds
	ret

_sub_009 endp

_sub_010 proc near

	and     byte ptr cs:[DRIVE_FLAGS], 0feh
	ret

_sub_010 endp

ifndef BIOS_20121112
	db	000h
endif

_sub_011 proc near

	push    ax
	push    bx
	push    cx
	push    dx
	xor     cx, cx
	mov     bx, 000ah

_loc_042:
	xor     dx, dx
	div     bx
	push    dx
	inc     cx
	cmp     ax, 0
	jnz     _loc_042
	mov     ah, 2

_loc_043:
	pop     ax
	xor     ah, ah
	add     al, 30h
	call    _sub_020
	dec     cx
	jnz     _loc_043
	pop     dx
	pop     cx
	pop     bx
	pop     ax
	ret

_sub_011 endp

_sub_019 proc near

	pushf
	cmp     al, 61h
	jb      _loc_044
	cmp     al, 7ah
	jnbe    _loc_044
	and     al, 5fh

_loc_044:
	popf
	ret

_sub_019 endp

_sub_012 proc near

_loc_046:
	mov     ah, 1
	int     16h
	jz      _loc_045
	xor     ax, ax
	int     16h
	jmp     _loc_046

_loc_045:
	ret

_sub_012 endp

_sub_020 proc near

	push    ax
	push    cx
	push    dx
	mov     ah, 0ah
	mov     bh, 0
	mov     cx, 1
	int     10h
	mov     ah, 3
	mov     bh, 0
	int     10h
	inc     dx
	mov     ah, 2
	mov     bh, 0
	int     10h
	pop     dx
	pop     cx
	pop     ax
	ret

_sub_020 endp

_print_string proc near

	push    ax
	push    bx
	push    di
	mov     di, bp

_loc_048:
	mov     al, es:[di]
	cmp     al, 0
	jz      _loc_047
	mov     ah, 0eh
	mov     bh, 0
	int     10h
	inc     di
	jmp     _loc_048

_loc_047:
	pop     di
	pop     bx
	pop     ax
	ret

_print_string endp

_hex_digits:
	db	'0123456789ABCDEF'

_dead_07aa proc near

	push    ax
	push    bx
	push    dx

_dead_07aa endp

_dead_07ad proc near

	push    ds
	push    cs
	pop     ds
	lea     bx, ds:_hex_digits
	push    bx
	mov     al, dl
	shr     al, 1
	shr     al, 1
	shr     al, 1
	shr     al, 1
	; xlatb ds:[bx+al]:
	db      0d7h
	mov     ah, 0eh
	mov     bh, 0
	int     10h
	pop     bx
	mov     al, dl
	and     al, 0fh
	; xlatb ds:[bx+al]:
	db      0d7h
	mov     ah, 0eh
	mov     bh, 0
	int     10h
	pop     ds
	pop     dx
	pop     bx
	pop     ax
	ret

_dead_07ad endp

_dead_print_hex_word proc near

	xchg    dh, dl
	call    _dead_07aa
	xchg    dh, dl
	call    _dead_07aa
	ret

_dead_print_hex_word endp

_dead_dump_sector proc near

	push    ax
	push    bx
	push    cx
	push    dx
	push    di
	mov     di, bp
	mov     al, 0dh
	mov     ah, 0eh
	mov     bh, 0
	int     10h
	mov     al, 0ah
	mov     ah, 0eh
	mov     bh, 0
	int     10h
	mov     cx, 0200h

_loc_049:
	mov     al, es:[di]
	mov     ah, 0eh
	mov     bh, 0
	int     10h
	inc     di
	loop    _loc_049
	mov     al, 0dh
	mov     ah, 0eh
	mov     bh, 0
	int     10h
	mov     al, 0ah
	mov     ah, 0eh
	mov     bh, 0
	int     10h
	pop     di
	pop     dx
	pop     cx
	pop     bx
	pop     ax
	ret

_dead_dump_sector endp

_sub_021 proc near

	push    cx
	push    di
	xor     al, al

_loc_050:
	add     al, es:[di]
	inc     di
	loop    _loc_050
	not     al
	inc     al
	pop     di
	pop     cx
	ret

_sub_021 endp

_dead_082f proc near

	mov     dx, cs
	mov     es, dx
	mov     ah, 3
	mov     bh, 0
	int     10h
	ret

_dead_082f endp

_io_delay proc near

	push    ax
	in      al, 80h
	in      al, 80h
	in      al, 80h
	pop     ax
	ret

_io_delay endp

_dead_0843 proc near

	push    cx
	mov     cx, 0010h

_loc_051:
	loop    _loc_051
	pop     cx
	ret

_dead_0843 endp

_dead_084b proc near

	push    cx
	push    ax
	mov     cx, 0ffffh

_loc_052:
	in      al, 80h
	loop    _loc_052
	pop     ax
	pop     cx
	ret

_dead_084b endp

_sub_013 proc near

	sti
	push    cx
	sub     ax, ax
	int     1ah
	mov     bx, dx

_loc_053:
	push    bx
	sub     ax, ax
	int     1ah
	pop     bx
	cmp     dx, bx
	jz      _loc_053
	pop     cx
	ret

_sub_013 endp

_dead_post10 proc near

	push    ax
	push    bx
	push    cx
	push    dx
	out     10h, al
	call    _dead_084b
	pop     dx
	pop     cx
	pop     bx
	pop     ax
	ret

_dead_post10 endp

_sub_022 proc near

	mov     bx, ax
	mov     ax, dx
	xor     dx, dx
	div     cx
	xchg    ax, bx
	div     cx
	xchg    bx, dx
	ret

_sub_022 endp

	db	000h

_ide_select proc near

	push    ax
	push    dx
	xor     ah, ah
	and     al, 1
	jz      _loc_054
	mov     ah, 10h

_loc_054:
	mov     al, cs:[IDE_DEVHEAD]
	push    ax
	and     al, 10h
	; cmp ah, al:
	db      038h, 0c4h
	pop     ax
	jz      _loc_055
	and     al, 0efh
	or      al, ah
	mov     cs:[IDE_DEVHEAD], al
	call    _ide_wait_not_busy

_loc_055:
	pop     dx
	pop     ax
	ret

_ide_select endp

_ide_identify proc near

	push    ax
	push    dx
	mov     al, 0ech
	mov     cs:[IDE_STATUS], al
	call    _io_delay
	call    _ide_wait_not_busy
	jb      _loc_056
	call    _ide_wait_drq
	jnb     _loc_056
	mov     al, 0a1h
	mov     cs:[IDE_STATUS], al
	call    _ide_wait_not_busy
	jb      _loc_056
	call    _ide_wait_drq

_loc_056:
	pop     dx
	pop     ax
	ret

_ide_identify endp

_ide_read_sector proc near

	push    ax
	push    cx
	push    si
	push    ds
	push    cs
	pop     ds
	mov     si, IDE_DATA_WINDOW
	mov     cx, 0100h
	; repe movsw:
	db      0f3h, 0a5h
	pop     ds
	pop     si
	pop     cx
	pop     ax
	ret

_ide_read_sector endp

_ide_write_sector proc near

	push    cx
	push    es
	push    di
	push    cs
	pop     es
	mov     di, IDE_DATA_WINDOW
	mov     cx, 0100h
	; repe movsw:
	db      0f3h, 0a5h
	pop     di
	pop     es
	pop     cx
	ret

_ide_write_sector endp

_ide_read_chs proc near

	push    bx
	push    cx
	push    dx
	push    di
	push    si
	mov     di, bx
	mov     bl, al
	and     dl, 1
	mov     al, dl
	call    _ide_select
	push    ds
	push    si
	call    _sub_041
	call    _chs_to_lba
	pop     si
	pop     ds
	mov     ch, 20h
	mov     cl, bl
	call    _ide_taskfile_lba
	mov     ah, 080h
	mov     cl, bl
	xor     ch, ch
	cli

_loc_058:
	call    _ide_wait_drq
	jb      _loc_057
	call    _ide_read_sector
	loop    _loc_058
	sti
	clc
	mov     ah, 0
	mov     al, bl

_loc_057:
	pop     si
	pop     di
	pop     dx
	pop     cx
	pop     bx
	ret

_ide_read_chs endp

_sub_042 proc near

	push    ds
	push    dx
	push    bx
	push    cx
	push    si
	push    es
	and     dl, 1
	push    ax
	mov     al, dl
	call    _ide_select
	pop     ax
	mov     si, bx
	push    es
	pop     ds
	mov     bl, al
	push    ds
	push    si
	call    _sub_041
	call    _chs_to_lba
	pop     si
	pop     ds
	mov     ch, 30h
	mov     cl, bl
	call    _ide_taskfile_lba
	mov     ah, 080h
	jb      _loc_059
	xor     ch, ch
	cli

_loc_060:
	call    _ide_wait_drq
	jb      _loc_059
	call    _ide_write_sector
	loop    _loc_060
	sti
	mov     ah, 0
	mov     al, bl
	clc

_loc_059:
	pop     es
	pop     si
	pop     cx
	pop     bx
	pop     dx
	pop     ds
	ret

_sub_042 endp

_ide_verify_chs proc near

	push    dx
	and     dl, 1
	push    ax
	mov     al, dl
	call    _ide_select
	pop     ax
	mov     bl, al
	push    ds
	push    si
	call    _sub_041
	call    _chs_to_lba
	pop     si
	pop     ds
	mov     ch, 40h
	mov     cl, bl
	call    _ide_taskfile_lba

_loc_061:
	call    _ide_wait_not_busy
	mov     ah, 080h
	jb      _loc_061
	mov     al, cs:[IDE_STATUS]
	test    al, 1
	clc
	jz      _loc_062
	stc

_loc_062:
	pop     dx
	ret

_ide_verify_chs endp

_sub_043 proc near

	ret

_sub_043 endp

_ide_taskfile_lba proc near

	push    ax
	push    bx
	push    dx
	call    _ide_wait_not_busy
	jb      _loc_063
	push    ax
	mov     bx, IDE_REG_BASE
	add     bx, 2
	mov     al, cl
	mov     cs:[bx], al
	inc     bx
	pop     ax
	mov     cs:[bx], ax
	add     bx, 2
	mov     al, dl
	mov     cs:[bx], al
	inc     bx
	mov     al, cs:[bx]
	and     al, 10h
	or      al, 40h
	and     dh, 0fh
	or      al, dh
	mov     cs:[bx], al
	inc     bx
	mov     al, ch
	mov     cs:[bx], al
	clc

_loc_063:
	pop     dx
	pop     bx
	pop     ax
	ret

_ide_taskfile_lba endp

_ide_wait_not_busy proc near

	push    ax
	push    cx
	push    dx
	mov     cx, 0ffffh

_loc_065:
	mov     al, cs:[IDE_STATUS]
	out     10h, al
	test    al, 080h
	clc
	jz      _loc_064
	call    _io_delay
	loop    _loc_065
	stc

_loc_064:
	pop     dx
	pop     cx
	pop     ax
	ret

_ide_wait_not_busy endp

_ide_wait_drq proc near

	push    ax
	push    cx
	push    dx
	mov     cx, 0ffffh

_loc_067:
	mov     al, cs:[IDE_STATUS]
	test    al, 8
	clc
	jnz     _loc_066
	test    al, 1
	stc
	jnz     _loc_066
	call    _io_delay
	loop    _loc_067
	stc

_loc_066:
	pop     dx
	pop     cx
	pop     ax
	ret

_ide_wait_drq endp

_dead_0a21 proc near

	push    dx
	mov     ah, 20h
	mov     al, cs:[IDE_STATUS]
	test    al, 088h
	jnz     _loc_068
	test    al, 1
	jz      _loc_069
	mov     al, cs:[IDE_ERROR]
	mov     ah, 0ah
	test    al, 080h
	jnz     _loc_070
	mov     ah, 4
	test    al, 10h
	jnz     _loc_070
	mov     ah, 2
	test    al, 1
	jnz     _loc_070
	mov     ah, 10h
	test    al, 40h
	jnz     _loc_070
	mov     ah, 5
	test    al, 2
	jnz     _loc_070
	mov     ah, 0bbh
	test    al, 4
	jz      _loc_070
	mov     al, cs:[IDE_STATUS]
	mov     ah, 0aah
	test    al, 40h
	jz      _loc_070
	mov     ah, 0cch
	test    al, 20h
	jnz     _loc_070
	mov     ah, 40h
	test    al, 10h
	jz      _loc_070
	mov     ah, 0bbh
	jmp     _loc_070

_loc_069:
	test    al, 4
	jz      _loc_071
	mov     ah, 11h

_loc_070:
	stc
	pop     dx
	ret

_loc_071:
	mov     ah, 0

_loc_068:
	ret

_dead_0a21 endp

_edd_read proc near

	push    cx
	push    dx
	push    es
	push    di
	push    ax
	mov     al, dl
	call    _ide_select
	pop     ax
	mov     ax, ds:[si + 2]
	stc
	test    ah, 0
	jnz     _loc_072
	mov     cs:[IDE_COUNT], al
	mov     al, ds:[si + 8]
	mov     cs:[IDE_SECTOR], al
	mov     al, ds:[si + 9]
	mov     cs:[IDE_CYL_LO], al
	mov     al, ds:[si + 00ah]
	mov     cs:[IDE_CYL_HI], al
	mov     ah, ds:[si + 00bh]
	and     ah, 0fh
	mov     al, cs:[IDE_DEVHEAD]
	and     al, 0f0h
	or      al, ah
	mov     cs:[IDE_DEVHEAD], al
	mov     cs:[IDE_STATUS], al
	mov     cx, ds:[si + 2]
	xor     ch, ch
	mov     di, ds:[si + 6]
	mov     es, di
	mov     di, ds:[si + 4]

_loc_073:
	call    _ide_wait_drq
	jb      _loc_072
	call    _ide_read_sector
	loop    _loc_073
	sti
	mov     ah, 0
	clc

_loc_072:
	pop     di
	pop     es
	pop     dx
	pop     cx
	ret

_edd_read endp

_edd_write proc near

	push    cx
	push    dx
	push    ds
	push    si
	push    ax
	mov     al, dl
	call    _ide_select
	pop     ax
	mov     ax, ds:[si + 2]
	stc
	test    ah, 0
	jnz     _loc_074
	mov     cs:[IDE_COUNT], al
	mov     al, ds:[si + 8]
	mov     cs:[IDE_SECTOR], al
	mov     al, ds:[si + 9]
	mov     cs:[IDE_CYL_LO], al
	mov     al, ds:[si + 00ah]
	mov     cs:[IDE_CYL_HI], al
	mov     ah, ds:[si + 00bh]
	and     ah, 0fh
	mov     al, cs:[IDE_DEVHEAD]
	and     al, 0f0h
	or      al, ah
	mov     cs:[IDE_DEVHEAD], al
	mov     al, 30h
	mov     cs:[IDE_STATUS], al
	mov     cx, ds:[si + 2]
	xor     ch, ch
	mov     dx, ds:[si + 6]
	push    dx
	mov     si, ds:[si + 4]
	pop     ds
	cli

_loc_075:
	call    _ide_wait_drq
	jb      _loc_074
	call    _ide_write_sector
	loop    _loc_075
	sti
	mov     ah, 0
	clc

_loc_074:
	pop     si
	pop     ds
	pop     dx
	pop     cx
	ret

_edd_write endp

_dead_0b47 proc near

	push    ax
	push    cx
	push    dx
	mov     ax, ds:[si + 2]
	stc
	test    ah, 0
	jnz     _loc_076
	mov     cs:[IDE_COUNT], al
	mov     al, ds:[si + 8]
	mov     cs:[IDE_SECTOR], al
	mov     al, ds:[si + 9]
	mov     cs:[IDE_CYL_LO], al
	mov     al, ds:[si + 00ah]
	mov     cs:[IDE_CYL_HI], al
	mov     al, 40h
	mov     cs:[IDE_STATUS], al
	call    _ide_wait_not_busy
	mov     al, cs:[IDE_STATUS]
	test    al, 1
	mov     ah, 0
	clc
	jz      _loc_076
	mov     al, cs:[IDE_ERROR]
	mov     ah, 5
	stc

_loc_076:
	pop     dx
	pop     cx
	pop     ax
	ret

_dead_0b47 endp

_chs_to_lba proc near

	push    cx
	push    bx
	push    bp
	mov     bp, cx
	and     bp, 3fh
	xchg    ch, cl
	rol     ch, 1
	rol     ch, 1
	and     ch, 3
	mov     ah, ds:[si + 2]
	mov     al, ds:[si + 00eh]
	push    ax
	push    cx
	xor     ah, ah
	push    ax
	xor     ch, ch
	mov     cl, dh
	mul     cx
	mov     cx, bp
	xor     ch, ch
	dec     cx
	add     ax, cx
	mov     bx, ax
	pop     cx
	pop     ax
	mul     cx
	pop     cx
	xchg    ch, cl
	xor     ch, ch
	mul     cx
	add     ax, bx
	adc     dx, 0
	pop     bp
	pop     bx
	pop     cx
	ret

_chs_to_lba endp

_msg_press_esc:
ifdef BIOS_20121112
	db	13, 10
endif
	db	'Press [ESC] for boot menu...', 13, 10, 0

_msg_no_boot:
	db	'No boot device available.', 13, 10, 'Press F1 to retry or ', 0

_msg_menu_top:
	db	13, 10, '   **********************', 13, 10, '   *     Boot  Menu     *', 13, 10, '****************************', 0

_msg_item_open:
	db	13, 10, ' * ', 0

_msg_item_close:
	db	' *', 0

_msg_floppy:
	db	': Floppy disk drive ', 0

_msg_colon:
	db	': ', 0

_msg_non_xtide:
	db	'Non XT-IDE device  ', 0

_msg_rom_basic:
ifdef BIOS_20121112
	db	': BASIC or Cartridge ', 0
else
	db	': ROM BASIC          ', 0
endif

_msg_menu_press:
	db	13, 10, '****************************', 13, 10, '   * Press ', 0

_msg_menu_select:
	db	' to select *', 13, 10, '   ***********************'
_msg_crlf_tail:
	db	13, 10, 0

_msg_missing_os:
	db	'Missing operating system.', 13, 10, 0

_msg_basic_error:
	db	'Error loading BASIC.', 0

_msg_blank_line:
	db	'                                                                      ', 13, 0

_int19h proc near

	push    cs
	pop     es
	mov     cl, cs:_boot_delay
	xor     ch, ch
	jcxz    _loc_077
	push    cx
	lea     bp, ds:_msg_press_esc
	call    _print_string
	pop     cx

_loc_079:
	call    _sub_013
	mov     ax, 0100h
	int     16h
	cmp     al, 1bh
	jz      _loc_078
	loop    _loc_079

_loc_077:
	mov     dl, cs:_boot_drive_1
	xor     dh, dh
	call    _sub_016
	mov     dl, cs:_boot_drive_2
	xor     dh, dh
	call    _sub_016
	push    cs
	pop     es
	mov     dl, cs:_boot_drive_3
	cmp     dl, 0
	jz      _loc_080
	call    _sub_017
	lea     bp, ds:_msg_crlf_tail
	call    _print_string

_loc_080:
	lea     bp, ds:_msg_no_boot
	call    _print_string
	lea     bp, ds:_msg_press_esc
	call    _print_string

_loc_081:
	call    _sub_012
	xor     ax, ax
	int     16h
	cmp     ah, 3bh
	jz      _loc_077
	cmp     al, 1bh
	jnz     _loc_081

_loc_078:
	call    _sub_018
ifdef BIOS_20121112
	; bl = the last menu entry, BASIC: the highest bit of the valid keys
	mov     ax, dx
	shr     ax, 1
	mov     bx, 0

_loc_098:
	cmp     ax, 0
	jz      _loc_082
	shr     ax, 1
	inc     bx
	jmp     _loc_098
endif

_loc_082:
	call    _sub_012
	call    _sub_014
	jb      _loc_082
ifdef BIOS_20121112
	; cmp al, bl:
	db      038h, 0d8h
	jnz     _loc_099
	call    _sub_017
	jmp     _loc_080

_loc_099:
endif
	call    _sub_015
	; cmp al, cl:
	db      038h, 0c8h
	jb      _loc_083
	cmp     cl, 1
	jnbe    _loc_084
	inc     cl
	cmp     cl, 1
	jnz     _loc_084
	inc     cl

_loc_084:
	sub     al, cl
	or      al, 080h
	mov     dl, al
	push    ax
	push    cx
	push    dx
	mov     ah, 15h
	int     13h
	pop     dx
	pop     cx
	cmp     ah, 3
	pop     ax
	jz      _loc_083
	call    _sub_017
	jmp     _loc_080

_loc_083:
	mov     dl, al
	call    _sub_016
	push    cs
	pop     es
	jmp     _loc_080

_int19h endp

_sub_014 proc near

	push    bx
	push    cx
	mov     bx, 1
	xor     ax, ax
	int     16h
	call    _sub_019
	sub     al, 41h
	mov     cl, al
	shl     bx, cl
	; test bx, dx:
	db      085h, 0d3h
	clc
	jnz     _loc_085
	stc

_loc_085:
	pop     cx
	pop     bx
	ret

_sub_014 endp

_sub_015 proc near

	push    ax
	int     11h
	xor     cx, cx
	test    ax, 1
	jz      _loc_086
	mov     cx, ax
	rol     cl, 1
	rol     cl, 1
	and     cx, 3
	inc     cx

_loc_086:
	pop     ax
	ret

_sub_015 endp

_sub_016 proc near

	test    dl, 7fh
	jz      _loc_087
	mov     cs:[DRIVE_MAP_0], dl
	and     dl, 080h
	mov     cs:[DRIVE_MAP_1], dl

_loc_087:
	xor     ax, ax
	mov     ds, ax
	mov     es, ax
	mov     si, 5

_loc_089:
	mov     ax, 0201h
	mov     cx, 1
	mov     bx, 7c00h
	int     13h
	jnb     _loc_088
	dec     si
	jnz     _loc_089
	stc
	ret

_loc_088:
	cmp     dx, 080h
	jb      _loc_090
	cmp     word ptr ds:[bx + 01feh], 0aa55h
	jz      _loc_090
	push    cs
	pop     es
	lea     bp, ds:_msg_missing_os
	call    _print_string
	stc
	ret

_loc_090:
	push    es
	push    bx
	retf

_sub_016 endp

_sub_017 proc near

	xor     ax, ax
	mov     ds, ax
	mov     es, ax
	int     18h
	push    cs
	pop     es
	lea     bp, ds:_msg_blank_line
	call    _print_string
	lea     bp, ds:_msg_basic_error
	call    _print_string
	ret

_sub_017 endp

_sub_018 proc near

	push    ax
	push    bx
	push    cx
	push    ds
	push    es
	push    bp
	push    si
	push    di
	mov     byte ptr cs:[DRIVE_MAP_1], 0ffh
	lea     bp, ds:_msg_menu_top
	call    _print_string
	xor     di, di
	call    _sub_015
	mov     al, 43h
	mov     bx, 4
	jcxz    _loc_091
	mov     al, 41h
	mov     ah, 30h
	mov     bx, 1

_loc_092:
	lea     bp, ds:_msg_item_open
	call    _print_string
	call    _sub_020
	lea     bp, ds:_msg_floppy
	call    _print_string
	xchg    ah, al
	call    _sub_020
	xchg    ah, al
	lea     bp, ds:_msg_item_close
	call    _print_string
	or      di, bx
	shl     bx, 1
	inc     ah
	inc     al
	loop    _loc_092
	cmp     al, 43h
	jnb     _loc_091
	mov     al, 43h
	shl     bx, 1

_loc_091:
	mov     dl, 080h
	push    ax
	xor     ax, ax
	mov     ds, ax
	mov     cl, cs:[DRIVE_COUNT]
	xor     ch, ch
	pop     ax
	cmp     cl, 0
	jz      _loc_093

_loc_095:
	lea     bp, ds:_msg_item_open
	call    _print_string
	call    _sub_020
	lea     bp, ds:_msg_colon
	call    _print_string
	call    _sub_023
	jnb     _loc_094
	lea     bp, ds:_msg_non_xtide
	call    _print_string

_loc_094:
	lea     bp, ds:_msg_item_close
	call    _print_string
	or      di, bx
	shl     bx, 1
	inc     al
	inc     dl
	loop    _loc_095

_loc_093:
	or      di, bx
	shl     bx, 1
	lea     bp, ds:_msg_item_open
	call    _print_string
	call    _sub_020
	lea     bp, ds:_msg_rom_basic
	call    _print_string
	lea     bp, ds:_msg_item_close
	call    _print_string
	mov     bl, al
	lea     bp, ds:_msg_menu_press
	call    _print_string
	call    _sub_015
	mov     al, 43h
	jcxz    _loc_096
	mov     al, 41h

_loc_096:
	call    _sub_020
	mov     al, 2dh
	call    _sub_020
	mov     al, bl
	call    _sub_020
	lea     bp, ds:_msg_menu_select
	call    _print_string
	mov     dx, di
	pop     di
	pop     si
	pop     bp
	pop     es
	pop     ds
	pop     cx
	pop     bx
	pop     ax
	ret

_sub_018 endp

_sub_023 proc near

	push    es
	push    di
	push    ax
	push    bx
	mov     bx, 07c0h
	mov     es, bx
	xor     bx, bx
	mov     ah, 25h
	int     13h
	jb      _loc_097
	mov     di, bx
	call    _sub_005

_loc_097:
	pop     bx
	pop     ax
	pop     di
	pop     es
	ret

_sub_023 endp

_TEXT ends

end
