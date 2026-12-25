; =====================================================================
; TABENG.ENG v1 - motor de testes por vetores para a placa IC TEST CARD
; (Fairy / Yih-Lung 1984), com a biblioteca de vetores Tabajara (opcao E).
;
; Carregado pelo ICTESTER.SYSTEM em $0800; biblioteca (ICTL v2) em $1500.
; Volta ao menu com JMP $B800 (carregador residente).
;
; Hardware (confirmado com o ICTDIAG na placa real):
;   PIAs em $C084+slot*16: PA $84/$85, PB $86/$87, PC $88/$89,
;   PD $8A/$8B, PE $8C/$8D, PF $8E/$8F (CR=0 -> DDR, CR=4 -> dados)
;   posicoes do soquete: indice 0-7 = PA0-7, 8-15 = PB0-7, 16-18 = PC0-2
;   mux de nivel: PE0-7 / PF0-7 / PC3,PC4,PC5 (um por vez)
;   comparador em $Cn00 bits 0-1: 1 = H, 2 = L, 0 = intermediario
;   PC7=1 PC6=0 = modo padrao dos testes
;
; Formato dos vetores: nucleo_v1.s e libict_v2.py
; =====================================================================

LIB     = $1500
MENU    = $B800          ; v2: carregador v4+ vive em $B800
HOME    = $FC58
COUT    = $FDED
CROUT   = $FD8E
RDKEY   = $FD0C
GETLN   = $FD6A
PRBYTE  = $FDDA
WAIT    = $FCA8
BELL    = $FF3A
INBUF   = $0200

ptr     = $06              ; ponteiro geral (impressao)
rec     = $08              ; registro do CI atual
vp      = $EB              ; ponteiro do vetor atual
lp      = $ED              ; ponteiro de varredura da biblioteca

        .org $0800

start:  cld
        ldx #$FF
        txs
        jsr HOME
        ; confere a biblioteca
        lda LIB
        cmp #'I'
        bne badlib
        lda LIB+1
        cmp #'C'
        bne badlib
        jmp askslot
badlib: ldx #<t_badlib
        ldy #>t_badlib
        jsr print
        jsr RDKEY
        jmp MENU

askslot:
        ldx #<t_slot
        ldy #>t_slot
        jsr print
@k:     jsr RDKEY
        and #$7F
        cmp #'1'
        bcc @k
        cmp #'8'
        bcs @k
        pha
        ora #$80
        jsr COUT
        pla
        and #$07
        sta slot
        asl
        asl
        asl
        asl
        sta slot16
        lda slot
        ora #$C0
        sta rdcmp+2
        jsr hwinit

; ---------------------------------------------------------- tela principal
banner: jsr HOME
        ldx #<t_ban1
        ldy #>t_ban1
        jsr print
        ; familia (tamanho em LIB+7, texto em LIB+8)
        ldx #0
@f:     cpx LIB+7
        beq @fe
        lda LIB+8,x
        ora #$80
        cmp #' '|$80       ; sem os espacos do fim
        beq @fe
        jsr COUT
        inx
        bne @f
@fe:    lda #')'|$80
        jsr COUT
        jsr CROUT
        lda LIB+6          ; no. de CIs (16 bits, < 1000)
        sta tmp2+1
        lda LIB+5
        jsr prnum
        ldx #<t_ban2
        ldy #>t_ban2
        jsr print

prompt: jsr CROUT
        lda #'I'|$80
        jsr COUT
        lda #'C'|$80
        sta $33            ; prompt do GETLN
        jsr GETLN          ; X = tamanho, texto em $0200
        stx inlen
        cpx #0
        bne havein
        ; RETURN vazio: repete o ultimo teste
        lda lastok
        beq prompt
        jmp dotest
havein: lda INBUF
        and #$7F
        cmp #'?'
        bne @n1
        jmp listall
@n1:    cmp #'M'
        bne @n2
        ldx inlen
        cpx #1
        bne @n2
        jsr hwsafe
        jmp MENU
@n2:    cmp #'S'
        bne @n3
        ldx inlen
        cpx #1
        bne @n3
        jmp search
@n3:    jsr normalize      ; -> key[], keylen
        lda keylen
        beq prompt
        jsr findic         ; -> rec / C=1 se nao achou
        bcc @found
        ldx #<t_nf
        ldy #>t_nf
        jsr print
        jmp prompt
@found: lda rec
        sta lastrec
        lda rec+1
        sta lastrec+1
        lda #1
        sta lastok
dotest: lda lastrec
        sta rec
        lda lastrec+1
        sta rec+1
        ldy #2             ; posicao especial no soquete? avisa e espera
        lda (rec),y
        and #$0C
        beq @std
        ldx #<t_jmp
        ldy #>t_jmp
        and #4
        beq @av
        ldx #<t_555
        ldy #>t_555
@av:    jsr print
        jsr RDKEY
        pha
        jsr CROUT
        pla
        cmp #$9B           ; ESC desiste
        bne @std
        jmp prompt
@std:
        ldx #<t_testing
        ldy #>t_testing
        jsr print
        jsr prname
        lda #' '|$80
        jsr COUT
        lda #'.'|$80
        jsr COUT
        jsr COUT
        jsr COUT
        jsr runtest
        jsr report
        jmp prompt

; ---------------------------------------------------------- relatorio
report: lda result
        bne @bad
        ldx #<t_ok
        ldy #>t_ok
        jsr print
        jsr longbeep
        rts
@bad:   cmp #2
        bne @err
        ldx #<t_power
        ldy #>t_power
        jsr print
        jsr beep5
        rts
@err:   ldx #<t_err
        ldy #>t_err
        jsr print
        jsr CROUT
        ldx #<t_vec
        ldy #>t_vec
        jsr print
        lda failvec+1
        sta tmp2+1
        lda failvec
        jsr prnum
        ldx #<t_pin
        ldy #>t_pin
        jsr print
        lda failpin
        jsr prdec
        ldx #<t_exp
        ldy #>t_exp
        jsr print
        ldx failexp
        lda expch,x
        jsr COUT
        ldx #<t_got
        ldy #>t_got
        jsr print
        ldx failcmp
        lda cmpch,x
        jsr COUT
        jsr beep5
        rts

; ---------------------------------------------------------- busca (S)
search: ldx #<t_pinos      ; quantos pinos? (evita ligar a alimentacao no lugar errado)
        ldy #>t_pinos
        jsr print
@kp:    jsr RDKEY
        and #$7F
        cmp #'1'
        bcc @kp
        cmp #'4'
        bcs @kp
        and #3
        tax
        lda ptab-1,x
        sta sp
        ldx #<t_search
        ldy #>t_search
        jsr print
        lda #0
        sta nfound
        jsr firstrec
@lp:    jsr atend
        beq @end
        lda lp
        sta rec
        lda lp+1
        sta rec+1
        ldy #2             ; pula os que pedem posicao especial ou jumper
        lda (rec),y
        and #$0C
        bne @nx
        iny
        lda (rec),y
        clc
        adc #4
        tay
        lda (rec),y
        cmp sp
        bne @nx
        jsr runtest
        lda result
        bne @nx
        lda #' '|$80
        jsr COUT
        jsr prname
        inc nfound
@nx:    jsr nextrec
        lda $C000          ; tecla interrompe
        bpl @lp
        bit $C010
@end:   lda nfound
        bne @o
        ldx #<t_none
        ldy #>t_none
        jsr print
@o:     ldx #<t_over
        ldy #>t_over
        jsr print
        jmp prompt

; ---------------------------------------------------------- lista (?)
listall:
        jsr firstrec
        lda #0
        sta col
        sta lines
        jsr CROUT
@lp:    jsr atend
        beq @end
        lda lp
        sta rec
        lda lp+1
        sta rec+1
        jsr prname
        ; preenche ate 7 colunas
        ldy #3
        lda (rec),y
        tax
@pad:   cpx #7
        bcs @pd
        lda #' '|$80
        jsr COUT
        inx
        bne @pad
@pd:    inc col
        lda col
        cmp #5
        bne @nx
        lda #0
        sta col
        jsr CROUT
        inc lines
        lda lines
        cmp #20
        bne @nx
        lda #0
        sta lines
        ldx #<t_more
        ldy #>t_more
        jsr print
        jsr RDKEY
        pha
        jsr CROUT
        pla
        cmp #$9B           ; ESC para a lista
        beq @end
@nx:    jsr nextrec
        jmp @lp
@end:   jsr CROUT
        jmp prompt

; ---------------------------------------------------------- nome / busca
; normaliza a entrada: tira letras iniciais (CD, SN, HEF...); depois de "74"
; tira as letras da familia (LS, HC, HCT, S, F, ALS...). Fica: digitos + sufixo.
normalize:
        ldx #0
        ldy #0
@skip:  cpx inlen          ; pula letras/espacos/traços iniciais
        beq @done
        lda INBUF,x
        and #$7F
        cmp #'0'
        bcc @sk1
        cmp #'9'+1
        bcc @dig
@sk1:   inx
        bne @skip
@dig:   ; copia digitos; se os 2 primeiros forem "74", pula letras logo apos
        lda INBUF,x
        and #$7F
        cmp #'0'
        bcc @oth
        cmp #'9'+1
        bcs @oth
        sta key,y
        iny
        inx
        cpy #2
        bne @chk
        lda key
        cmp #'7'
        bne @chk
        lda key+1
        cmp #'4'
        bne @chk
@lt:    cpx inlen          ; pula letras de familia
        beq @done
        lda INBUF,x
        and #$7F
        cmp #'A'
        bcc @chk
        inx
        bne @lt
@chk:   cpx inlen
        beq @done
        cpy #8
        bcs @done
        jmp @dig
@oth:   cmp #'-'
        beq @ign
        cmp #' '
        beq @ign
        cmp #'a'
        bcc @up
        and #$DF
@up:    sta key,y          ; sufixo (ex.: 4063B)
        iny
@ign:   inx
        jmp @chk
@done:  sty keylen
        rts

; ---------------------------------------------------------- som / texto
longbeep:
        ldx #120
@l:     lda $C030
        ldy #200
@d:     dey
        bne @d
        dex
        bne @l
        rts
beep5:  lda #5
        sta tmp
@b:     jsr BELL
        lda #$60
        jsr WAIT
        dec tmp
        bne @b
        rts

print:  stx ptr
        sty ptr+1
        ldy #0
@l:     lda (ptr),y
        beq @e
        ora #$80
        jsr COUT
        iny
        bne @l
@e:     rts

; imprime o numero de 16 bits A + 256*(tmp2+1), sem zeros na frente
prnum:  sta tmp2
        lda #0
        sta nz
        ldy #4
@d:     ldx #0
@s:     lda tmp2
        cmp dtab,y
        lda tmp2+1
        sbc dtab+1,y
        bcc @o
        sta tmp2+1
        lda tmp2
        sbc dtab,y
        sta tmp2
        inx
        bne @s
@o:     txa
        ora nz
        bne @p
        cpy #0
        bne @n
@p:     txa
        ora #'0'|$80
        sta nz
        sty sp
        jsr COUT
        ldy sp
@n:     dey
        dey
        bpl @d
        rts
dtab:   .word 1,10,100
nz:     .byte 0
sp:     .byte 0
ptab:   .byte 14,16,20

; imprime A (0..99) em decimal
prdec:  ldx #0
@t:     cmp #10
        bcc @u
        sbc #10
        inx
        bne @t
@u:     pha
        txa
        beq @s
        ora #'0'|$80
        jsr COUT
@s:     pla
        ora #'0'|$80
        jmp COUT

expch:    .byte "?01LHZCK"
cmpch:    .byte "ZHL?"           ; 0=meio 1=H 2=L

t_badlib: .byte "LIBRARY NOT LOADED.",$0D,"PRESS ANY KEY.",0
t_slot:   .byte "I.C. TESTER - TABAJARA LIBRARY",$0D,$0D
          .byte "CARD IN WHICH SLOT (1-7)? ",0
t_ban1:   .byte "I.C. TESTER - TABAJARA (",0
t_ban2:   .byte " ICS. PUT GND AT THE BOTTOM.",$0D
          .byte "IC NUMBER (E.G. 74LS123, 4094, 555)",$0D
          .byte "RETURN=REPEAT S=SEARCH ?=LIST M=MENU",0
t_nf:     .byte $0D,"NOT IN THE LIBRARY.",0
t_testing:.byte "TESTING ",0
t_ok:     .byte $0D,"RESULT: TEST OK !",0
t_err:    .byte $0D,"RESULT: TEST ERROR",0
t_power:  .byte $0D,"LEVEL ERROR, POWER LOW (IC REVERSED?)",0
t_vec:    .byte "VECTOR ",0
t_pin:    .byte " PIN ",0
t_exp:    .byte " EXPECTED ",0
t_got:    .byte " READ ",0
t_search: .byte $0D,"SEARCHING (ANY KEY STOPS):",0
t_pinos:  .byte $0D,"PINS OF THE IC: 1=14  2=16  3=20 ? ",0
t_555:    .byte $0D,"555: TURN THE IC (NOTCH DOWN)",$0D
          .byte "PIN 1 IN HOLE 13, PIN 8 IN HOLE 8",$0D
          .byte "(2 FREE ROWS AT THE BOTTOM)",$0D,"ANY KEY = TEST, ESC = CANCEL",0
t_jmp:    .byte $0D,"JUMPER HOLES 19 AND 20.",$0D
          .byte "ANY KEY = TEST, ESC = CANCEL",0
t_none:   .byte " NONE",0
t_over:   .byte $0D,"OVER",0
t_more:   .byte "-- MORE --",0


        .include "nucleo_v1.s"
        .assert * <= LIB, error, "motor invade a biblioteca"
