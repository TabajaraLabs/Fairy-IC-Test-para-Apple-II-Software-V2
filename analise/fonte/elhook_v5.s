; =====================================================================
; TABHOOK.ENG v5 - integra a biblioteca de vetores Tabajara DENTRO dos programas originais
; A (TEST.2), B (CMOS.2) e C (HMOS.2) da placa IC TEST CARD.
; Carregado em $4300 (sobre o resto de fonte do assembler, area nao usada);
; biblioteca ICTL da familia em $5000.
;
; Patches em cada binario (so 2):
;   $0946: JSR <imprime copyright>  ->  JSR VERx  (imprime e acrescenta 2 linhas)
;   <NA>  : inicio do "THIS NO. IS UNAVAILABLE"  ->  JMP NAx
; NAx: se o CI estiver na biblioteca, testa e salta para os caminhos da
; propria Fairy de "passou"/"falhou" (TEST OK, TEST ERROR, bipes, Ctrl-L e
; Ctrl-S continuam iguais); se nao estiver, segue o fluxo original.
; =====================================================================

LIB     = $5000
COUT1   = $FDF0
COUT    = $FDF0
WAIT    = $FCA8
VTAB    = $FC22

ptr     = $06
rec     = $08
vp      = $EB
lp      = $ED
cfg     = $EF              ; ponteiro p/ a configuracao do binario ($EF/$F0)
tmpw    = $FA              ; ponteiro temporario ($FA/$FB)

        .org $4300

        jmp verT           ; $4300
        jmp naT            ; $4303
        jmp verC           ; $4306
        jmp naC            ; $4309
        jmp verH           ; $430C
        jmp naH            ; $430F
        jmp naTr           ; $4312  prefixo recusado (TEST.2)
        jmp naCr           ; $4315  prefixo recusado (CMOS.2)
        jmp naHr           ; $4318  prefixo recusado (HMOS.2)

; configuracao por binario (offsets C_*)
C_PRINT = 0                ; rotina original que imprime o copyright
C_NA    = 2                ; inicio do handler "nao disponivel"
C_V5E   = 4                ; variavel do 1o STA do handler (LDA #0 / STA v5e)
C_SRCH  = 6                ; flag do modo busca (Ctrl-S)
C_HI    = 8                ; centena (BCD)
C_LO    = 10               ; dezena/unidade (BCD)
C_PFX   = 12               ; prefixo digitado (2 chars)
C_DIG   = 14               ; digitos digitados (3 chars, $A0 = branco)
C_PASS  = 16               ; caminho "passou" da Fairy
C_FAIL  = 18               ; caminho "falhou"
C_CNT   = 20               ; total de CIs (2 bytes)
C_REDO  = 23               ; despachante (2 bytes) e familia padrao (2 letras)
C_FAM   = 22               ; 0 = TTL/HC ("74"), 1 = CMOS ("40"/"45")

cfgT:   .word $0CEA,$0C72,$0F5E,$0F5D,$0F4E,$0F4D,$0F58,$0F5A,$0C0A,$0BDE,288
        .byte 0
        .word $0F68
        .byte 'L'|$80,'S'|$80
cfgC:   .word $0CB6,$0C3E,$0FAE,$0FAD,$0F9E,$0F9D,$0FA8,$0FAA,$0EC2,$0BE1,122
        .byte 1
cfgH:   .word $0CD5,$0C5D,$0F4B,$0F4A,$0F3B,$0F3A,$0F45,$0F47,$0BF5,$0BC9,205
        .byte 0
        .word $0F55
        .byte 'H'|$80,'C'|$80

setT:   lda #<cfgT
        ldx #>cfgT
        bne setc
setC:   lda #<cfgC
        ldx #>cfgC
        bne setc
setH:   lda #<cfgH
        ldx #>cfgH
setc:   sta cfg
        stx cfg+1
        rts

verT:   jsr setT
        jmp ver
verC:   jsr setC
        jmp ver
verH:   jsr setH
        jmp ver
naT:    jsr setT
        jmp na
naC:    jsr setC
        jmp na
naH:    jsr setH
        jmp na
naTr:   jsr setT
        jmp naraw
naCr:   jsr setC
        jmp naraw
naHr:   jsr setH
        jmp naraw

; le palavra cfg+Y -> tmpw
getw:   lda (cfg),y
        sta tmpw
        iny
        lda (cfg),y
        sta tmpw+1
        rts


; ---------------------------------------------------------- versao na tela
ver:    ldy #C_PRINT       ; chama a rotina original (imprime o copyright)
        jsr getw
        jsr callw
        lda $24
        pha
        lda $25
        pha
        ; linha 3: "nnn ICS AVAILABLE FOR TEST"
        lda #3
        sta $25
        jsr VTAB
        lda #7
        sta $24
        ldy #C_CNT
        jsr getw
        jsr prdec3
        ldx #<t_avail
        ldy #>t_avail
        jsr print
        ; linha 6: versao
        lda #6
        sta $25
        jsr VTAB
        lda #1
        sta $24
        ldx #<t_ver
        ldy #>t_ver
        jsr print
        ; linha 7: refaz o copyright (1984 original + 2026 da expansao),
        ; terminando na coluna 37 como as linhas de cima (a 39 e' cortada em muitos monitores)
        lda #7
        sta $25
        jsr VTAB
        lda #0
        sta $24
        ldx #40
@sp:    lda #' '|$80
        jsr COUT1
        dex
        bne @sp
        lda #7
        sta $25
        jsr VTAB
        lda #19
        sta $24
        ldx #<t_copy
        ldy #>t_copy
        jsr print
        pla
        sta $25
        jsr VTAB
        pla
        sta $24
        rts
callw:  jmp (tmpw)

; ---------------------------------------------------------- nao disponivel
na:     lda LIB            ; biblioteca carregada?
        cmp #'I'
        bne orig
        lda LIB+1
        cmp #'C'
        bne orig
        lda #1
        sta usebm          ; numero BCD: usa o filtro do mapa de bits
        jsr bcdname        ; nome a partir do numero BCD (ja convertido pela Fairy)
        jsr cmospfx        ; CMOS: "40"/"45" do campo (na busca a Fairy tambem o atualiza)
        jmp look
; prefixo recusado pela Fairy: o numero nao foi convertido, os digitos estao intactos
naraw:  lda LIB
        cmp #'I'
        bne orig
        lda LIB+1
        cmp #'C'
        bne orig
        lda #0
        sta usebm          ; texto cru: sem filtro (pode ter letras, ex. 4063B)
        jsr rawname
look:   lda keylen
        beq orig
        jsr findq
        bcc found
orig:   ; familia que a Fairy recusa ou nao tem (74F00, 74S02, 74ACT74...): se ela conhece o
        ; numero em LS (A) ou HC (C), troca a familia e despacha de novo. O numero digitado
        ; mora em $C0-$C6 (prefixo, familia, 3 digitos).
        ldy #C_FAM
        lda (cfg),y
        bne orig2          ; CMOS nao tem familia
        ldy #C_SRCH
        jsr getw
        ldy #0
        lda (tmpw),y
        bne orig2          ; busca: numeros gerados pela Fairy
        ldy #C_REDO
        jsr getw           ; tmpw = inicio do despachante ; familia padrao em seguida
        ldy #C_REDO+2
        lda (cfg),y
        cmp $C2
        bne @tr
        iny
        lda (cfg),y
        cmp $C3
        beq orig2          ; ja e' a padrao: nao existe mesmo
@tr:    ldy #C_REDO+2
        lda (cfg),y
        sta $C2
        iny
        lda (cfg),y
        sta $C3
        jmp (tmpw)
orig2:  ; executa as instrucoes substituidas (LDA #0 / STA v5e) e volta
        ldy #C_V5E
        jsr getw
        lda #0
        ldy #0
        sta (tmpw),y
        ldy #C_NA
        jsr getw
        lda tmpw
        clc
        adc #5
        sta tmpw
        bcc @j
        inc tmpw+1
@j:     jmp (tmpw)

found:  ; slot e comparador vem da propria Fairy ($DA = slot*16, $D9 = $Cn)
        lda $DA
        sta slot16
        lda $D9
        sta rdcmp+2
        jsr hwprep
        jsr runtest
        ldy #C_V5E         ; mesmo efeito do inicio do handler original
        jsr getw
        lda #0
        ldy #0
        sta (tmpw),y
        lda result
        bne @f
        ldy #C_PASS
        jsr getw
        jmp (tmpw)
@f:     ldy #C_FAIL
        jsr getw
        jmp (tmpw)

; prefixo do nome: "74" (TTL/HC) ou "4x" (CMOS: do campo digitado)
pfxname:
        ldy #C_FAM
        lda (cfg),y
        bne @c
        lda #'7'
        sta key
        lda #'4'
        sta key+1
        rts
@c:     lda #'4'
        sta key
        lda #'0'
        sta key+1
        rts

; CMOS: troca o "40" pelo "4x" digitado no campo do prefixo, se numerico
cmospfx:
        ldy #C_FAM
        lda (cfg),y
        beq @x
        ldy #C_PFX
        jsr getw
        ldy #1
        lda (tmpw),y
        and #$7F
        cmp #'0'
        bcc @x
        cmp #'9'+1
        bcs @x
        sta key+1
@x:     rts

rawname:
        jsr pfxname
        jsr cmospfx
        ldy #C_DIG
        jsr getw
        ldx #2
        ldy #0
@l:     sty tmpy
        lda (tmpw),y
        and #$7F
        cmp #'0'
        bcc @n
        cmp #'9'+1
        bcs @n
        sta key,x
        inx
@n:     ldy tmpy
        iny
        cpy #3
        bne @l
        cpx #3             ; so 1 digito: completa com 0 na frente
        bne @k
        lda key+2
        sta key+3
        lda #'0'
        sta key+2
        ldx #4
@k:     cpx #5             ; 3 digitos com 0 na frente (036): tira o zero, como a Fairy faz
        bne @k2
        lda key+2
        cmp #'0'
        bne @ok
        lda key+3
        sta key+2
        lda key+4
        sta key+3
        dex
        bne @ok            ; sempre
@k2:    cpx #2
        bne @ok
        ldx #0
@ok:    stx keylen
        rts

bcdname:
        jsr pfxname
        ldx #2
        ldy #C_HI
        jsr getw
        ldy #0
        lda (tmpw),y
        beq @nh
        ora #'0'
        sta key,x
        inx
@nh:    stx tmpy
        ldy #C_LO
        jsr getw
        ldy #0
        lda (tmpw),y
        pha
        lsr
        lsr
        lsr
        lsr
        ora #'0'
        ldx tmpy
        sta key,x
        inx
        pla
        and #$0F
        ora #'0'
        sta key,x
        inx
        stx keylen
        rts

; ---------------------------------------------------------- filtro rapido
; Mapa de bits de 1000 posicoes por prefixo: BM0 = "74" (TTL/HC) ou "40" (CMOS),
; BM1 = "45" (CMOS). Construido na 1a chamada. Um numero ausente e' descartado
; com uma leitura de bit (a busca Ctrl-S da Fairy chama o gancho ~500 vezes).
BM0     = $4F00
BM1     = $4F80

; key/keylen -> C=0 achou (rec) / C=1 nao achou
findq:  lda usebm
        beq @full
        lda bmok
        bne @t
        jsr bmbuild
@t:     ldx #0
@c:     lda key,x          ; copia key -> kbuf
        sta kbuf,x
        inx
        cpx keylen
        bne @c
        stx kblen
        jsr kbval
        bcs @full          ; formato inesperado: busca completa
        lda BM0,x
        and tmask
        bne @full
        sec                ; bit apagado: nao existe
        rts
@full:  jmp findic

; monta os mapas de bits a partir da biblioteca
bmbuild:
        lda #0
        tax
@z:     sta BM0,x
        inx
        bne @z
        jsr firstrec
@rec:   jsr atend
        beq @done
        ldy #3
        lda (lp),y
        cmp #4
        bcc @nx
        cmp #6
        bcs @nx
        sta kblen
        tax
@cp:    iny                ; nome em lp+4..
        lda (lp),y
        sta kbuf-4,y
        dex
        bne @cp
        jsr kbval
        bcs @nx
        lda BM0,x
        ora tmask
        sta BM0,x
@nx:    jsr nextrec
        jmp @rec
@done:  lda #1
        sta bmok
        rts

; kbuf/kblen -> X = indice no mapa (BM0 + sel), tmask = bit ; C=1 se invalido
kbval:  ldx #0             ; todos digitos?
        beq @d
@bad:   sec
        rts
@d:     lda kbuf,x
        cmp #'0'
        bcc @bad
        cmp #'9'+1
        bcs @bad
        inx
        cpx kblen
        bne @d
        ; seletor pelo prefixo
        ldy #C_FAM
        lda (cfg),y
        bne @cm
        lda kbuf
        cmp #'7'
        bne @bad
        lda kbuf+1
        cmp #'4'
        bne @bad
        lda #0
        beq @sel
@cm:    lda kbuf
        cmp #'4'
        bne @bad
        lda kbuf+1
        cmp #'0'
        beq @s0
        cmp #'5'
        bne @bad
        lda #$80
        bne @sel
@s0:    lda #0
@sel:   sta bmsel
        ; valor decimal dos digitos 2..kblen-1 (16 bits)
        lda #0
        sta val
        sta val+1
        ldx #2
@v:     ; val = val*10 + digito
        lda val
        sta tw
        lda val+1
        sta tw+1
        asl val
        rol val+1
        asl val
        rol val+1          ; *4
        lda val
        clc
        adc tw
        sta val
        lda val+1
        adc tw+1
        sta val+1          ; *5
        asl val
        rol val+1          ; *10
        lda kbuf,x
        and #$0F
        clc
        adc val
        sta val
        bcc @n
        inc val+1
@n:     inx
        cpx kblen
        bne @v
        ; indice = val >> 3 (0..124), bit = val & 7
        lda val
        and #7
        tay
        lda bits,y
        sta tmask
        lda val+1
        lsr
        sta tw+1
        lda val
        ror
        lsr tw+1
        ror
        lsr tw+1
        ror
        cmp #125
        bcc @ok
        sec
        rts
@ok:    ora bmsel
        tax
        clc
        rts

usebm:  .byte 0
bmok:   .byte 0
bmsel:  .byte 0
tmask:  .byte 0
val:    .word 0
tw:     .word 0
kblen:  .byte 0
kbuf:   .res 8


; registradores de E/S que a Fairy talvez ainda nao tenha preparado
hwprep: lda #$FF
        ldy #3
        jsr wrdir
        lda #$FF
        ldy #4
        jsr wrdir
        lda #$FF
        ldy #5
        jsr wrdir
        lda #0
        ldy #4
        jsr wrdat
        lda #0
        ldy #5
        jsr wrdat
        lda #$80
        sta pc76
        lda #0
        sta pcmux
        rts

print:  stx ptr
        sty ptr+1
        ldy #0
@l:     lda (ptr),y
        beq @e
        ora #$80
        jsr COUT1
        iny
        bne @l
@e:     rts

; imprime tmpw (100..999)
prdec3: ldy #4             ; Y = 4 centenas, 2 dezenas, 0 unidades
@d:     ldx #0
@s:     lda tmpw
        cmp dtab,y
        lda tmpw+1
        sbc dtab+1,y
        bcc @o
        sta tmpw+1
        lda tmpw
        sbc dtab,y
        sta tmpw
        inx
        bne @s
@o:     sty tmpy
        txa
        ora #'0'|$80
        jsr COUT1
        ldy tmpy
        dey
        dey
        bpl @d
        rts
dtab:   .word 1,10,100

t_avail: .byte " ICS AVAILABLE FOR TEST",0
t_ver:   .byte "VERSION 2.1 EXPANDED BY TABAJARA LABS",0
t_copy:  .byte "COPYRIGHT 1984/2026",0
tmpy:    .byte 0

        .include "nucleo_v1.s"
        .assert * <= BM0, error, "gancho invade os mapas de bits"
