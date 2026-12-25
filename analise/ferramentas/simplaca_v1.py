"""Simulador da placa v3: 6502 (py65) + 3 PIAs + chaves de alimentacao + comparador + modelo do datasheet no soquete."""
import os, sys
AQUI = os.path.dirname(os.path.abspath(__file__))
GERADOR = os.environ.get('GERADOR', os.path.join(AQUI, '../../../beeprog-novos-vetores-de-teste-de-integrados/gerador'))   # modelos dos CIs
DADOS = os.environ.get('DADOS', os.path.join(AQUI, '../../nova_versao/arquivos_v14'))
sys.path[:0] = [AQUI, GERADOR]
from py65.devices.mpu6502 import MPU
import libict_v2 as L
SW={7:(0,0),8:(1,0),17:(6,0),18:(7,0)}; GS={10:2,13:3,14:4,15:5}
class Placa:
    def __init__(s, mod=None, n=14, vcc=None, gnd=None, rot=False, falha=None, jmp=False):
        s.ddr=[0]*6; s.dat=[0]*6; s.cr=[0]*6; s.n=n; s.mod=mod; s.falha=falha; s.jmp=jmp; s.conf=0; s.lig=False; s.r={}
        if mod:
            P=lambda i:L.pos(n,i,rot); s.P={i:P(i) for i in set(mod.ent)|set(mod.sai)}; s.vs=[P(i) for i in vcc]; s.gs=[P(i) for i in gnd]; s.inv={v:k for k,v in s.P.items()}
        s.at()
    def drv(s,p):
        k=L.linha(p)
        if k is None: return None
        a,b=(0,k) if k<8 else (1,k-8) if k<16 else (2,k-16)
        return s.dat[a]>>b&1 if s.ddr[a]>>b&1 else None
    def ali(s,p):
        if p==20 or (p==19 and s.jmp): return 1
        d=s.dat[3] if s.ddr[3]==255 else 0xC3
        if p in SW and not d>>SW[p][0]&1: return 1
        if p in GS and d>>GS[p]&1: return 0
        return s.drv(p)
    def at(s):
        if not s.mod: return
        on=all(s.ali(p)==1 for p in s.vs) and all(s.ali(p)==0 for p in s.gs)
        if on and not s.lig: s.m=s.mod(); s.m.ant=None
        s.lig=on
        if not on: s.r={}; return
        p={}
        for i in s.m.ent:
            v=s.ali(s.P[i])
            if v is None and i not in s.m.bi: v=1
            p[i]=v
        f=s.falha
        if f and f[0]=='ent' and p.get(f[1]) is not None: p[f[1]]=f[2]
        if s.m.ant is None: s.m.ant=dict(p)
        s.r=dict(s.m.passo(p)); s.m.ant=p
        if f and f[0]=='sai': s.r[f[1]]=f[2]
    def niv(s,p):                                  # nivel eletrico: 0,1,None
        a=s.ali(p); i=s.inv.get(p) if s.mod else None; o=s.r.get(i) if i else None
        if o in ('L','H'):
            o=int(o=='H')
            if a is not None and a!=o: s.conf+=1
            return a if a is not None else o
        if o is None and i in (s.mod.sai if s.mod and s.lig else ()) and a is None and i in s.r: return 'X'   # desconhecido
        return a
    def ef(s,p):
        v=s.niv(p)
        if v=='X': return 'X'
        if v is None:
            if not 11<=p<=18 or not s.dat[2]&0x80: return 1
        return v
    def wr(s,o,v):
        p,c=o>>1,o&1
        if c: s.cr[p]=v; return
        if s.cr[p]&4:
            if s.dat[p]==v: return
            s.dat[p]=v
        else:
            if s.ddr[p]==v: return
            s.ddr[p]=v
        if p<4: s.at()
    def rd(s,o):
        p,c=o>>1,o&1
        if c: return s.cr[p]
        if not s.cr[p]&4: return s.ddr[p]
        v=0
        for b in range(8):
            if s.ddr[p]>>b&1: v|=s.dat[p]&1<<b
            elif p<3:
                k=b+8*p
                if k>18: continue
                q=k+3 if k<16 else (1,2,19)[k-16]; e=s.ef(q)
                if e is None: e=0 if s.dat[2]&0x40 else 1
                if e=='X': e=0
                v|=e<<b
        return v
    def comp(s):
        l=[k+3 for k in range(8) if s.dat[4]>>k&1]+[k+11 for k in range(8) if s.dat[5]>>k&1]+[p for p,b in ((1,8),(2,16),(19,32)) if s.dat[2]&b]
        if len(l)!=1: return 0
        return {1:1,0:2,None:0,'X':3}[s.ef(l[0])]
def maq(pl, slot=4):
    base=0xC084+slot*16
    class Me:
        def __init__(s): s.m=bytearray(65536)
        def __getitem__(s,a):
            if isinstance(a,slice): return s.m[a]
            if a>>8==0xC0 and base<=a<base+12: return pl.rd(a-base)
            if a==0xC000+slot*256: return pl.comp()
            return s.m[a]
        def __setitem__(s,a,v):
            if isinstance(a,slice): s.m[a]=v; return
            if a>>8==0xC0 and base<=a<base+12: pl.wr(a-base,v)
            s.m[a]=v
    return MPU(memory=Me())
def listagem(fonte):
    """monta o fonte com ca65 e devolve a listagem (para achar os enderecos das rotinas)"""
    import subprocess, tempfile
    d = tempfile.mkdtemp(); subprocess.run(['ca65', fonte+'.s', '-l', d+'/x.lst', '-o', d+'/x.o'], cwd=AQUI+'/../fonte', check=True)
    return open(d+'/x.lst').read()
