"""Todos os CIs das bibliotecas: binario real do motor (TABENG) x placa x modelo do datasheet."""
# precisa de: pip install py65, ca65 no PATH e o gerador do repositorio beeprog-novos-vetores (variavel GERADOR)
import sys,re,time,random; from simplaca_v1 import *
import motor,t74d,tmpu,tintel,ve
from motor import CIS
from multiprocessing import Pool
lst=listagem('tabeng_v1')
def adr(n):
    m=re.search(r'^([0-9A-F]{6})r? +\d +(?:[0-9A-Fxr]{2}\s+)*%s:'%n,lst,re.M); return int(m.group(1),16)
def modelo(nome):
    al={'74445':'7445','74902':'7407','40014':'40106','8095':'DM8095','8096':'DM8096','8097':'DM8097','8098':'DM8098'}
    n=al.get(nome,nome); c=CIS.get(n); 
    if c: return c.mod,c.n,c.v,c.g
    M={'555':(ve.MODELOS['NE555'],8,(8,),(1,)),'556':(ve.MODELOS['NE556'],14,(14,),(7,))}
    M['7555']=M['555']
    if nome[:4]=='1489': ve.lineares(); M[nome]=(ve.MODELOS['MC1489'],14,(14,),(7,))
    return M.get(nome)
def roda(lib,off,falha=None,trace=False):
    d=open(DADOS+'/'+lib,'rb').read(); r=d[off:]; fl=r[2]; nome=r[4:4+r[3]].decode(); q=modelo(nome)
    if not q: return nome,None,'sem modelo'
    mod,n,v,g=q; pl=Placa(mod,n,v,g,bool(fl&4),falha,bool(fl&8)); m=maq(pl); me=m.memory
    e=open(DADOS+'/TABENG.ENG','rb').read(); me.m[0x800:0x800+len(e)]=e; sz=r[0]|r[1]<<8; me.m[0x1500:0x1500+sz]=r[:sz]
    A=ADR; me.m[8]=0; me.m[9]=0x15; me.m[A['slot16']]=0x40; me.m[A['rdcmp']+2]=0xC4
    def call(a):
        m.sp=0xFF; me.m[0x1FF]=0xEF; me.m[0x1FE]=0xFF; m.sp=0xFD; m.pc=a; k=0
        while m.pc!=0xF000:
            if m.pc in (A['delay'],0xFCA8):
                m.pc=(me.m[0x100+m.sp+1]|me.m[0x100+m.sp+2]<<8)+1; m.sp+=2; continue
            m.step(); k+=1
            assert k<3e7
        return k
    call(A['hwinit']); pl.conf=0; k=call(A['runtest']); M=me.m
    res=M[A['result']]
    return nome,res,(M[A['failvec']]|M[A['failvec']+1]<<8,M[A['failpin']],M[A['failexp']],M[A['failcmp']]) if res else (pl.conf,k)
ADR={n:adr(n) for n in ('slot16','rdcmp','delay','hwinit','runtest','result','failvec','failpin','failexp','failcmp')}
def regs(lib):
    d=open(DADOS+'/'+lib,'rb').read(); o=16
    while d[o]|d[o+1]<<8: yield o; o+=d[o]|d[o+1]<<8
def job(a): return (a[0],)+roda(*a)
if __name__=='__main__':
    J=[(l,o) for l in ('TAB74.LIB','TAB40.LIB','TABINT.LIB') for o in regs(l)]; t=time.time(); ok=0
    with Pool(2) as p:
        for l,n,r,x in p.imap_unordered(job,J,4):
            if r==0: ok+=1; 
            else: print(l,n,r,x,flush=True)
            if r==0 and x[0]: print('conflito',n,x)
    print('ok',ok,'de',len(J),time.time()-t)
