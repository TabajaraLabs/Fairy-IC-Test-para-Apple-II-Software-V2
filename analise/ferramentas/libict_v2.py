#!/usr/bin/env python3
"""libict v2 - converte bibliotecas .lib (vetores Tabajara, CC BY 4.0) para o formato compacto ICTL v2
da placa IC TEST CARD (Fairy / Yih-Lung).

uso: libict_v2.py PASTA_DOS_LIB PASTA_DE_SAIDA      -> TAB74.LIB TAB40.LIB TABINT.LIB + lista_v14.json

Soquete ZIF de 20 posicoes: 3..10 = PA0..7, 11..18 = PB0..7, 1/2/19 = PC0..2; CI encostado embaixo.
Arquivo : "ICTL", 2, n (2 bytes), tamanho da familia (8), familia (8 letras) = 16 bytes; registros; 0,0,0
Registro: tamanho (2), flags, tam. do nome, nome, pinos, PD, no. de vetores (2), 10 bytes de alfabetos
          (19 nibbles, um por linha do soquete) e os vetores em bits, do mais alto para o mais baixo.
flags   : 1 = a Fairy ja testa em A ou B (o carregador pula) ; 2 = pular em C ; 4 = 555: girado 180 graus, com 2 linhas livres embaixo ;
          8 = jumper 19-20 no soquete
codigos : 0=X 1='0' 2='1' 3=L 4=H 5=Z 6=C 7=K
"""
import re, sys, struct, json, os
PD = {(17,10):0x87,(18,10):0x47,(20,10):0xC7,(8,13):0xC9,(7,14):0xD2,(7,15):0xE2}
ALF = ['X','0','1','L','01','LH','LZ','0C','1K','01CK','LHZX','01X0','01LH','H','Z','X01LHZCK']   # nibble -> alfabeto
LARG = [{1:0,2:1,4:2,8:3}[len(a)] for a in ALF]
CODE = {c:i for i,c in enumerate('X01LHZCK')}
FAIRY = {}
def le(fn):
    t = open(fn, encoding='latin-1').read().replace('\r',''); out = []
    for m in re.finditer(r'^\.(\S+)\s+(\d+)[^\n]*\n((?:(?!\.)[^\n]*\n?)*)', t, re.M):
        v = [re.sub(r'^V\d{3}\s*','',l.split(';')[0].strip().upper()).replace(' ','') for l in m.group(3).split('\n')]
        out.append((m.group(1).upper(), int(m.group(2)), [x for x in v if x]))
    return out
def pos(p, pin, rot=False):
    if rot: return pin+12 if pin <= 4 else pin     # 555: girado, pinos 5-8 nos furos 5-8, 1-4 nos 13-16
    n = p//2; s = pin+(10-n) if pin <= n else 10+(pin-n)
    return s
def linha(s):
    return s-3 if 3 <= s <= 18 else {1:16,2:17,19:18}.get(s)
def codifica(nome, p, vets, flags=0):
    if isinstance(p, tuple):                       # herdado: ja vem por linha do soquete
        p, pd, col, nv = p; return empacota(nome, p, pd, col, nv, flags)
    if p > 20: return None, 'mais de 20 pinos'
    rot = bool(flags & 4); jmp = bool(flags & 8)
    G = [i for i in range(p) if all(v[i]=='G' for v in vets)]; V = [i for i in range(p) if all(v[i]=='V' for v in vets)]
    prim = None; S = lambda i: pos(p, i+1, rot)
    for v in V:
        for g in G:
            q = (20 if jmp and S(v) == 19 else S(v), S(g))
            if q in PD and prim is None: prim = q; fora = {v, g}
    if prim is None:                               # VCC do CI pela porta (4049/4050): so se o VCC do codigo cair fora do CI ou em NC
        usados = {S(i) for v in vets for i,c in enumerate(v) if c != 'X'}
        for (vc, gg), _ in PD.items():
            g = [i for i in G if S(i) == gg]
            if g and vc not in usados and vc != 20: prim = (vc, gg); fora = {g[0]}; break
    if prim is None: return None, 'alimentacao sem chave: V%s G%s' % ([S(i) for i in V],[S(i) for i in G])
    col = [None]*19
    for i in range(p):
        if i in fora: continue
        k = linha(S(i)); c = ''.join(v[i] for v in vets).replace('G','0').replace('V','1')
        if k is None:
            if set(c) <= {'X'}: continue
            return None, f'pino {i+1} sem porta'
        col[k] = c
    return empacota(nome, p, PD[prim], col, len(vets), flags)
def empacota(nome, p, pd, col, nv, flags):
    ids = []
    for c in col:
        s = set(c or 'X'); ids.append(min((j for j,a in enumerate(ALF) if s <= set(a)), key=lambda j:(LARG[j], j)))
    bits = ''
    for n in range(nv):
        for k in range(19):
            w = LARG[ids[k]]
            if w: bits += format(ALF[ids[k]].index(col[k][n]), f'0{w}b')
    bits += '0'*(-len(bits) % 8); nib = ids+[0]
    nm = nome.encode(); assert len(nm) <= 8, nome
    r = bytes([flags, len(nm)])+nm+bytes([p, pd])+struct.pack('<H', nv)+bytes(nib[2*j] | nib[2*j+1]<<4 for j in range(10))+bytes(int(bits[i:i+8],2) for i in range(0,len(bits),8))
    return struct.pack('<H', len(r)+2)+r, None
def decodifica(r):                                 # conferencia: registro -> (nome, linhas de codigo)
    nl = r[3]; nome = r[4:4+nl].decode(); o = 4+nl; n = r[o+2]|r[o+3]<<8; a = r[o+4:o+14]
    ids = [(a[k//2]>>(4*(k%2)))&15 for k in range(19)]; b = ''.join(format(x,'08b') for x in r[o+14:]); z = 0; L = []
    for _ in range(n):
        l = ''
        for j in ids:
            w = LARG[j]; l += ALF[j][int(b[z:z+w] or '0',2)]; z += w
        L.append(l)
    return nome, L
# existem so em TTL bipolar (ou CMOS sem uso pratico): em C nao entram, continuam em A e E
SO_TTL = set('''7419 7424 7434 7435 7439 7441 7443 7444 7454 7464 7465 7482 7487 7489 7491 7496 74128 74134
74135 74142 74143 74144 74168 74169 74170 74176 74177 74178 74179 74183 74184 74185 74246 74249 74276 74284
74285 74289 74290 74319 74340 74341 74344 74348 74357 74363 74364 74376 74381 74382 74398 74425 74426 74465
74466 74467 74468 74598 74599 74621 74622 74638 74639 74641 74642 74644 74689 74693 74740 74741 74744 74756
74757 74758 74759 74760 74762 74763 74795 74796 74797 74798 74189 74219'''.split())
def grava(fn, fam, itens):
    corpo = b''; n = 0; pul = []; lista = []
    for nome, p, v, fl in itens:
        r, e = codifica(nome, p, v, fl)
        if e: pul.append((nome, e)); continue
        nn, L = decodifica(r); nv = len(v) if v else p[3]; assert nn == nome and len(L) == nv
        if not v: p = p[0]
        corpo += r; n += 1; lista.append(dict(nome=nome, pinos=p, vetores=nv, herdado=not v, flags=fl, bytes=len(r)))
    d = b'ICTL\x02'+struct.pack('<H', n)+bytes([8])+fam.ljust(8).encode()+corpo+b'\0\0\0'
    open(fn,'wb').write(d); return lista, pul, len(d)
def herda(fn, nomes):                              # CIs sem modelo nosso: vem da biblioteca convertida da v13 (ICTL v1)
    d = open(fn,'rb').read(); o = 8+d[7]; out = {}
    while d[o]:
        n = d[o+1:o+1+d[o]].decode(); q = o+1+d[o]; p, pd, nv = d[q], d[q+1], d[q+2]|d[q+3]<<8; q += 4
        if n in nomes:
            col = [''.join('X01LHZCK01'[(d[q+10*v+k//2]>>(4*(k%2)))&15] for v in range(nv)) for k in range(19)]
            out[n] = (p, pd, col, nv)
        o = q+10*nv
    return out
def main(R, S, here=os.path.dirname(os.path.abspath(__file__))):
    fairy = {k:set(open(f'{here}/../elnec/lista_CIs_{k}.txt').read().split()) for k in ('TEST','CMOS','HMOS')}
    fh = {x.replace('74HC','74') for x in fairy['HMOS']}
    L = lambda *n: [c for x in n for c in le(f'{R}/tab_livre_{x}_v105.lib') if c[1] <= 20]
    res = {}
    dig = lambda n: n.isdigit() and n[:2] == '74' and len(n) <= 5
    # a Fairy lista estes CIs, mas responde UNAVAILABLE (ou so aceita sem familia): ficam tambem na biblioteca
    fairy['TEST'] -= set('7407 7417 74425 74426'.split()); fairy['CMOS'] -= set('4018 4019 4020 4029 4060'.split())
    i74 = []
    for c in L('ttl1','ttl2'):
        n = c[0]; i74.append((*c, (0 if dig(n) and n not in fairy['TEST'] else 1) | (0 if dig(n) and n not in fh and n not in SO_TTL else 2)))
    i40 = [(*c, 0 if c[0][:2] in ('40','45') and c[0].isdigit() and len(c[0]) <= 5 and c[0] not in fairy['CMOS'] else 1) for c in L('4000')]
    ii = [(*c, 0) for c in L('int','intel') if c[0] != '8185' and not c[0].startswith(('SN','8284'))]
    ii += [(*c, 8) for c in L('intel') if c[0].startswith('8284')]
    V13 = f'{here}/../../nova_versao/arquivos_v13'
    if not os.path.isdir(V13): V13 = f'{here}/../../nova_versao/arquivo/arquivos_v13'
    d74 = {c[0]:c for c in i74}; d40 = {c[0]:c for c in i40}
    i74 += [('74445', *d74['7445'][1:3], 0), ('74902', *d74['7407'][1:3], 1)]; i40.append(('40014', *d40['40106'][1:3], 0))
    for n, r in herda(V13+'/ELTTL.LIB', ('74123','7478')).items(): i74.append((n, r, None, 1 if n in fairy['TEST'] else 0))
    for n, r in herda(V13+'/EL4000.LIB', ('4054','4521','4538','40123')).items(): i40.append((n, r, None, 0))
    an = {c[0]:c for c in le(f'{R}/tab_anl_v105.lib')}
    ii += [(*an[n], 4) for n in ('NE555','TLC555')]+[(*an[n], 0) for n in ('NE556','MC1489','MC1489A')]
    ii = [(('555' if n=='NE555' else '7555' if n=='TLC555' else '556' if n=='NE556' else n.replace('MC','').replace('DM','')), p, v, f) for n,p,v,f in ii]
    for fn, fam, it in (('TAB74.LIB','74XX',i74),('TAB40.LIB','40XX',i40),('TABINT.LIB','INTERF.',ii)):
        l, pul, t = grava(f'{S}/{fn}', fam, it); res[fn] = l
        a = [x for x in l if not x['flags']&1]; c = [x for x in l if not x['flags']&2]
        print(fn, len(l), 'CIs', sum(x['vetores'] for x in l), 'vetores', t, 'bytes; A/B:', len(a), sum(x['bytes'] for x in a), 'bytes; C:', len(c), sum(x['bytes'] for x in c), '; fora:', pul)
    json.dump(res, open(f'{S}/lista_v14.json','w'), indent=0)
if __name__ == '__main__': main(sys.argv[1], sys.argv[2])
