; =====================================================================
; nucleo_v1.s - motor de vetores comum ao gancho (elhook_v5) e a opcao E (tabeng_v1)
; Le o registro ICTL v2 apontado por rec: vetores em bits, um alfabeto por linha do soquete.
; =====================================================================
; avanca lp para o proximo registro
nextrec:
        ldy #0
        lda (lp),y
        clc
        adc lp
        pha
        iny
        lda (lp),y
        adc lp+1
        sta lp+1
        pla
        sta lp
        rts

; lp = primeiro registro
firstrec:
        lda #<(LIB+16)
        sta lp
        lda #>(LIB+16)
        sta lp+1
        rts

; Z=1 se lp esta no fim da biblioteca
atend:  ldy #0
        lda (lp),y
        iny
        ora (lp),y
        rts

; procura key[] na biblioteca -> rec ; C=0 achou
findic: jsr firstrec
@lp:    jsr atend
        beq @nf
        ldy #3
        lda (lp),y
        cmp keylen
        bne @nx
        tax
@c:     iny                ; nome em lp+4..
        lda (lp),y
        cmp key-4,y
        bne @nx
        dex
        bne @c
        lda lp
        sta rec
        lda lp+1
        sta rec+1
        clc
        rts
@nx:    jsr nextrec
        jmp @lp
@nf:    sec
        rts

prname: ldy #3
        lda (rec),y
        tax
@l:     iny
        lda (rec),y
        ora #$80
        jsr COUT
        dex
        bne @l
        rts

; ---------------------------------------------------------- teste
; result: 0 = OK, 1 = erro de vetor, 2 = alimentacao
runtest:
        ldy #3
        lda (rec),y        ; tamanho do nome
        clc
        adc #4
        tay                ; Y -> pinos
        lda (rec),y
        sta pins
        iny
        lda (rec),y
        sta pdcode
        iny
        lda (rec),y
        sta nvec
        iny
        lda (rec),y
        sta nvec+1
        iny
        ldx #0             ; 19 alfabetos (nibbles) -> largura e base
@al:    lda (rec),y
        pha
        and #$0F
        jsr setalf
        pla
        lsr
        lsr
        lsr
        lsr
        cpx #19
        bcs @ae
        jsr setalf
        iny
        bne @al            ; sempre
@ae:    iny                ; Y -> primeiro byte de bits
        tya
        clc
        adc rec
        sta vp
        lda rec+1
        adc #0
        sta vp+1
        lda #$80           ; so o sentinela: o 1o bit pedido busca um byte
        sta bbuf
        lda #0
        sta result
        sta vecno
        sta vecno+1
        sta odir
        sta odir+1
        sta odir+2
        sta cdat           ; allin zera as portas
        sta cdat+1
        sta cdat+2
        ; tudo entrada, liga alimentacao
        jsr allin
        lda pdcode
        ldy #3
        jsr wrdat
        lda #$40
        jsr WAIT
        jsr powchk
        bcc @vl
        lda #2
        sta result
        bne @off
@vl:    lda vecno
        cmp nvec
        bne @go
        lda vecno+1
        cmp nvec+1
        beq @off
@go:    jsr decvec
        jsr dovec
        lda result
        bne @off
        inc vecno
        bne @vl
        inc vecno+1
        jmp @vl
@off:   jsr allin
        lda #$C3
        ldy #3
        jsr wrdat
        rts

; A = alfabeto da linha X ; avanca X (a 20a, que nao existe, so ocupa lugar)
setalf: sty tmp
        tay
        lda alfw,y
        sta wid,x
        lda alfb,y
        sta bas,x
        ldy tmp
        inx
        rts

; decodifica o proximo vetor: codes[0..18]
decvec: ldx #18
        stx k
        ldx #0
@l:     ldy wid,x
        lda #0
        cpy #0
        beq @z
@b:     asl bbuf           ; proximo bit no carry
        bne @g
        pha
        sty tmp
        ldy #0
        lda (vp),y
        inc vp
        bne @p
        inc vp+1
@p:     sec                ; sentinela
        rol
        sta bbuf
        ldy tmp
        pla
@g:     rol                ; acumula
        dey
        bne @b
@z:     clc
        adc bas,x
        tay
        lda alft,y
        sta codes,x
        inx
        cpx #19
        bne @l
        rts

; confere GND (e VCC quando visivel no mux) logo apos ligar
powchk: ldx #0
@f:     lda pdtab,x
        beq @ok            ; codigo nao tabelado: sem conferencia
        cmp pdcode
        beq @t
        inx
        inx
        inx
        bne @f
@t:     lda pdtab+1,x      ; linha do GND
        stx tmp
        sta mux
        jsr readmux
        cmp #2
        bne @bad
        ldx tmp
        lda pdtab+2,x      ; linha do VCC ($FF = nao visivel)
        cmp #$FF
        beq @ok
        sta mux
        jsr readmux
        cmp #1
        bne @bad
@ok:    clc
        rts
@bad:   sec
        rts

; executa um vetor (vp)
dovec:  ; decodifica nibbles -> mascaras
        lda #0
        ldx #8
@z:     sta mdir-1,x       ; mdir(3) mdat(3) + 2 extras
        dex
        bne @z
        lda #0
        sta k
@d:     jsr getnib
        tax
        lda isout,x
        beq @n
        jsr kbit           ; A = bit, X = porta (0..2)
        pha
        ora mdir,x
        sta mdir,x
        pla
        ldy kcode
        ldx kport
        pha
        lda isone,y
        beq @n0
        pla
        ora mdat,x
        sta mdat,x
        jmp @n
@n0:    pla
@n:     inc k
        lda k
        cmp #19
        bne @d
        ; 1) solta os pinos que deixam de ser saida; 2) dados; 3) liga as novas saidas
        ldx #2
@so:    lda odir,x
        and mdir,x
        sta tdir
        txa
        tay
        lda tdir
        cpy #2
        bne @s1
        ora #$F8
@s1:    stx tmp
        jsr wrdir
        ldx tmp
        lda mdir,x
        sta odir,x
        dex
        bpl @so
        jsr umaum          ; dados pino a pino, como no BeeProg (evita corridas)
        lda mdir
        ldy #0
        jsr wrdir
        lda mdir+1
        ldy #1
        jsr wrdir
        lda mdir+2
        ora #$F8
        ldy #2
        jsr wrdir
        ; pulsos de clock, um pino por vez (esquerda -> direita)
        ldx #16            ; ordem dos pinos do CI: linhas 16, 17, 0..15, 18
        stx k
@c:     jsr getnib
        cmp #6
        beq @cl
        cmp #7
        bne @cn
@cl:    jsr kbit
        sta tmp
        jsr pulse
@cn:    ldx k
        lda ordk,x
        sta k
        bpl @c
        jsr delay
        ; leitura
        lda #0
        ldy #0
        jsr rddat
        sta rd
        ldy #1
        jsr rddat
        sta rd+1
        ldy #2
        jsr rddat
        sta rd+2
        lda #0
        sta k
@r:     jsr getnib
        cmp #3
        bcc @rn
        cmp #6
        bcs @rn
        sta kcode
        lda k
        sta mux
        jsr readmux
        sta cmpv
        jsr kbit
        and rd,x
        sta dbit           ; 0 ou bit
        lda kcode
        cmp #3
        bne @h
        ; L: digital 0 e comparador 2
        lda dbit
        bne @fail
        lda cmpv
        cmp #2
        bne @fail
        beq @rn
@h:     cmp #4
        bne @zz
        lda dbit
        beq @fail
        lda cmpv
        cmp #1
        bne @fail
        beq @rn
@zz:    ; Z: lado PB -> intermediario; lado PA/PC -> nao pode ser L
        lda k
        cmp #8
        bcc @za
        cmp #16
        bcs @za
        lda cmpv
        bne @fail
        beq @rn
@za:    lda cmpv
        cmp #2
        beq @fail
@rn:    inc k
        lda k
        cmp #19
        bne @r
        rts
@fail:  lda #1
        sta result
        lda vecno
        sta failvec
        lda vecno+1
        sta failvec+1
        lda kcode
        sta failexp
        lda cmpv
        and #3
        sta failcmp
        ldx k
        lda k2pin,x        ; posicao do soquete
        jsr sock2pin       ; -> numero do pino do CI
        sta failpin
        rts

; leva as portas de cdat ate mdat mudando um pino por vez
umaum:  ldx #2             ; PC (pinos 1, 2 e 19 dos CIs de 20), PA, PB
@p:     ldy #0
@b:     lda cdat,x
        eor mdat,x
        and bits,y
        beq @n
        eor cdat,x
        sta cdat,x
        stx kport
        sty tmp
        cpx #2
        beq @c
        pha
        txa
        tay
        pla
        jsr wrdat          ; A = dado, Y = porta
        jmp @v
@c:     sta pcdrv
        jsr wrpc
@v:     ldx kport
        ldy tmp
@n:     iny
        cpy #8
        bne @b
        inx
        cpx #3
        bcc @w
        ldx #0             ; depois de PC vem PA
@w:     cpx #2
        bne @p
        rts

; codigo da linha k no vetor atual -> A (e kcode)
getnib: ldx k
        lda codes,x
        sta kcode
        rts

; A = mascara do bit do indice k, X = porta 0/1/2 (kport)
kbit:   lda k
        cmp #8
        bcc @a
        cmp #16
        bcc @b
        sec
        sbc #16
        tax
        lda bits,x
        ldx #2
        stx kport
        rts
@b:     sec
        sbc #8
        tax
        lda bits,x
        ldx #1
        stx kport
        rts
@a:     tax
        lda bits,x
        ldx #0
        stx kport
        rts

; pulso no pino k (C: L-H-L ; K: H-L-H). tmp = bit, kport = porta
pulse:  ldx kport
        lda mdat,x
        eor tmp
        sta mdat,x
        jsr wrport
        jsr delay
        ldx kport
        lda mdat,x
        eor tmp
        sta mdat,x
        jsr wrport
        rts
wrport: ldx kport
        cpx #2
        beq @c
        lda mdat,x
        txa
        tay
        lda mdat,y
        jmp wrdat
@c:     lda mdat+2
        sta pcdrv
        jmp wrpc

; posicao do soquete -> pino do CI (pins = 14/16/20)
sock2pin:
        sta tmp
        ldy #2             ; 555 girado: furos 5-8 = pinos 5-8, 13-16 = pinos 1-4
        lda (rec),y
        and #4
        beq @nr
        lda tmp
        cmp #11
        bcc @nx
        sbc #12
@nx:    rts
@nr:    lda pins
        lsr
        sta tmp2           ; n
        lda tmp
        cmp #11
        bcs @r
        ; esquerda: pino = s - (10 - n)
        lda #10
        sec
        sbc tmp2
        sta tmp2+1
        lda tmp
        sec
        sbc tmp2+1
        rts
@r:     ; direita: pino = n + (s - 10)
        lda tmp
        sec
        sbc #10
        clc
        adc tmp2
        rts

; ---------------------------------------------------------- hardware
portx:  tya
        asl
        ora slot16
        tax
        rts
wrdir:  pha
        jsr portx
        lda #0
        sta $C085,x
        pla
        sta $C084,x
        lda #4
        sta $C085,x
        rts
wrdat:  pha
        jsr portx
        pla
        sta $C084,x
        rts
rddat:  jsr portx
        lda $C084,x
        rts

hwinit: lda #$FF
        ldy #3
        jsr wrdir
        lda #$C3
        ldy #3
        jsr wrdat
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
        jsr allin
        rts

hwsafe: jsr allin
        lda #$C3
        ldy #3
        jsr wrdat
        rts

allin:  lda #0
        sta pcdrv
        ldy #0
        jsr wrdir
        lda #0
        ldy #1
        jsr wrdir
        lda #$F8
        ldy #2
        jsr wrdir
        lda #0
        ldy #0
        jsr wrdat
        lda #0
        ldy #1
        jsr wrdat
        jmp wrpc

wrpc:   lda pc76
        ora pcmux
        ora pcdrv
        ldy #2
        jmp wrdat

; le o comparador na linha mux (0..18) -> A (0..3)
readmux:
        lda mux
        cmp #8
        bcs @f
        tax
        lda bits,x
        ldy #4
        jsr wrdat
        jmp @rd
@f:     cmp #16
        bcs @c
        sec
        sbc #8
        tax
        lda bits,x
        ldy #5
        jsr wrdat
        jmp @rd
@c:     sec
        sbc #16
        tax
        lda pcmuxtab,x
        sta pcmux
        jsr wrpc
@rd:    jsr delay
rdcmp:  lda $C100          ; operando alto = $Cn (vem de $D9)
        and #$03
        pha
        lda #0
        ldy #4
        jsr wrdat
        lda #0
        ldy #5
        jsr wrdat
        lda #0
        sta pcmux
        jsr wrpc
        pla
        rts

delay:  ldy #40
@d:     dey
        bne @d
        rts

; ---------------------------------------------------------- tabelas
bits:     .byte $01,$02,$04,$08,$10,$20,$40,$80
pcmuxtab: .byte $08,$10,$20
; nibble -> pino e' saida do Apple? / nivel inicial 1?
isout:    .byte 0,1,1,0,0,0,1,1,1,1,0,0,0,0,0,0
isone:    .byte 0,0,1,0,0,0,0,1,0,1,0,0,0,0,0,0
; proxima linha na ordem dos pinos
ordk:     .byte 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,18,17,0,$FF
; indice k -> posicao do soquete
k2pin:    .byte 3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,1,2,19
; PD, linha do GND, linha do VCC ($FF = nao visivel)
pdtab:    .byte $87,7,14, $47,7,15, $C7,7,$FF, $C9,10,$FF, $D2,11,$FF, $E2,12,$FF, 0

; alfabetos: largura em bits, inicio em alft (mesma ordem de ALF em libict_v2.py)
alfw:     .byte 0,0,0,0,1,1,1,1,1,2,2,2,2,0,0,3
alfb:     .byte 0,1,2,3,4,6,8,10,12,14,18,22,26,30,31,32
alft:     .byte 0,1,2,3,1,2,3,4,3,5,1,6,2,7,1,2,6,7,3,4,5,0,1,2,0,1,1,2,3,4,4,5,0,1,2,3,4,5,6,7

; ---------------------------------------------------------- variaveis
slot:    .byte 0
slot16:  .byte 0
inlen:   .byte 0
key:     .res 9
keylen:  .byte 0
lastrec: .word 0
lastok:  .byte 0
pins:    .byte 0
pdcode:  .byte 0
nvec:    .word 0
vecno:   .word 0
result:  .byte 0
failvec: .word 0
failpin: .byte 0
failexp: .byte 0
failcmp: .byte 0
k:       .byte 0
kcode:   .byte 0
kport:   .byte 0
mux:     .byte 0
cmpv:    .byte 0
dbit:    .byte 0
mdir:    .res 3
mdat:    .res 3
extra:   .res 2
rd:      .res 3
pcdrv:   .byte 0
pcmux:   .byte 0
pc76:    .byte 0
tmp:     .byte 0
tmp2:    .word 0
col:     .byte 0
lines:   .byte 0
nfound:  .byte 0
wid:     .res 20
bas:     .res 20
codes:   .res 19
bbuf:    .byte 0
odir:    .res 3
cdat:    .res 3
tdir:    .byte 0
