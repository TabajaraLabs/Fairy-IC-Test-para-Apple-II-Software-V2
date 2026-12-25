"""Sistema completo: ICTESTER.SYSTEM + programa da Fairy + TABHOOK/TABENG + bibliotecas + placa + CI (modelo do datasheet)."""
import sys,os,json,time; from testa_biblioteca_v1 import *
def tela(M): return [''.join(chr((c&0x7f) if (c&0x7f)>=32 else 32) for c in M[0x400+(r&7)*0x80+(r>>3)*0x28:][:40]) for r in range(24)]
def sessao(chip, teclas, D=DADOS, falha=None, falta=(), maxc=90e6, girado=False, jmp=False, corre=None):
    pl=(Placa(*modelo(chip),girado,falha,jmp) if chip else Placa())
    m=maq(pl); me=m.memory; M=me.m; F={n:open(f'{D}/{n}','rb').read() for n in os.listdir(D) if n not in falta}
    M[0x2000:0x2000+len(F['ICTESTER.SYSTEM'])]=F['ICTESTER.SYSTEM']; keys=list(teclas.encode('latin-1')); of={}; log=[]; hist=[]
    def pc(c):
        ch,cv=M[0x24],M[0x25]; c&=0x7f
        if c==13: M[0x24]=0; M[0x25]=cv=cv+1
        elif c>=32:
            if cv<24 and ch<40: M[0x400+(cv&7)*0x80+(cv>>3)*0x28+ch]=c|0x80
            M[0x24]=ch+1
            if ch+1>=40: M[0x24]=0; M[0x25]=cv+1
        if M[0x25]>23:
            for r in range(23): a=0x400+(r&7)*0x80+(r>>3)*0x28; b=0x400+(r+1&7)*0x80+(r+1>>3)*0x28; M[a:a+40]=M[b:b+40]
            M[0x7d0:0x7f8]=b'\xa0'*40; M[0x25]=23
    def ret(): m.pc=(M[0x100+m.sp+1]|M[0x100+(m.sp+2&255)]<<8)+1; m.sp=m.sp+2&255
    def w(a): return M[a]|M[a+1]<<8
    m.pc=0x2000; m.sp=0xFF; D_=None; extra=0; fim='ciclos'
    dl={'TABHOOK.ENG':HD,'TABENG.ENG':ADR['delay']}
    while m.processorCycles+extra<maxc:
        p=m.pc
        if p>=0xC000 or p==0xBF00 or p==D_:
            if p==D_: extra+=206; ret()
            elif p in (0xFDED,0xFDF0): pc(m.a); ret()
            elif p==0xFD8E: pc(13); ret()
            elif p==0xFC58:
                for r in range(24): a=0x400+(r&7)*0x80+(r>>3)*0x28; M[a:a+40]=b'\xa0'*40
                M[0x24]=M[0x25]=0; ret()
            elif p==0xFCA8: extra+=(26+27*m.a+5*m.a*m.a)//2; m.a=0; ret()
            elif p in (0xFE84,0xFB2F,0xFE93,0xFE89,0xFF3A,0xFE80,0xFC22,0xFBDD): ret()
            elif p==0xFDDA:
                for c in f'{m.a:02X}': pc(ord(c))
                ret()
            elif p in (0xFD0C,0xFD35):
                if not keys: fim='tecla'; break
                hist.append((keys[0],(m.processorCycles+extra)/1.023e6)); m.a=keys.pop(0)|0x80; ret()
            elif p==0xFD6A:
                if not keys: fim='tecla'; break
                x=0; s=''
                while keys:
                    c=keys.pop(0); 
                    if c==13: break
                    M[0x200+x]=c|0x80; x+=1; pc(c)
                M[0x200+x]=0x8d; pc(13); m.x=x; ret()
            elif p==0xBF00:
                r=w(0x100+m.sp+1); cmd=M[r+1]; q=w(r+2); e=0
                if cmd==0xC7: M[w(q+1)]=0
                elif cmd==0xC8:
                    a=w(q+1); n=bytes(M[a+1:a+1+M[a]]).decode()
                    if n in F: of[1]=[F[n],0]; M[q+5]=1; D_=dl.get(n,D_)
                    else: e=0x46
                    log.append(f'OPEN {n} {e:02X}')
                elif cmd==0xCA:
                    f=of[1]; d=w(q+2); n=min(w(q+4),len(f[0])-f[1])
                    if n==0 and w(q+4): e=0x4C
                    assert d+n<=0xB400,(hex(d),n)
                    M[d:d+n]=f[0][f[1]:f[1]+n]; f[1]+=n; M[q+6]=n&255; M[q+7]=n>>8; top=d+n; log.append(hex(top)) if n>200 else None
                elif cmd==0x65: fim='QUIT'; break
                m.sp=m.sp+2&255; m.pc=r+4; m.a=e; m.p=(m.p|1) if e else (m.p&~1); m.p=(m.p&~2)|(0 if e else 2)
            else: fim=f'PC {p:04X}'; break
            continue
        if M[p]==0: fim=f'BRK {p:04X}'; break
        m.step()
    return tela(M),fim,(m.processorCycles+extra)/1.023e6,log,hist,M
h=listagem('elhook_v5'); HD=int(re.search(r'^([0-9A-F]{6})r? +\d +(?:[0-9A-Fxr]{2}\s+)*\s*delay:',h,re.M).group(1),16)
def mostra(x,l=range(24)):
    t,f,s,log,hi,_=x; print(f'--- {f} {s:.1f}s',log[-1:]); print('\n'.join('|'+t[i]+'|' for i in l if t[i].strip()))
if __name__=='__main__':
    ok=lambda *a,**k:mostra(sessao(*a,**k))
    ok(None,''); ok(None,'A4'); 
    ok('7400','A4\x0374LS000 '); 
