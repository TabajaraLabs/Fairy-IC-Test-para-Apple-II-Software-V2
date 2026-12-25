"""A, B e C pelo programa inteiro, um CI bom de cada vez, digitado como o usuario digita."""
from simcompleto_v3 import *
import json
F=AQUI+'/../..'
def job(a):
    op,n,k=a
    try: x=sessao(n,f'{op}4\x03{k}  ')
    except Exception as e: return op,n,'EXC '+repr(e)[:80],0
    r=[l for l in x[0] if 'RESULT' in l]; return op,n,(r[0].split('RESULT:')[1].strip() if r else '')+('' if x[1]=='tecla' else ' '+x[1]),x[2]
if __name__=='__main__':
    ls=json.load(open(F+'/analise/lista_v14.json')); fa={k:open(f'{F}/analise/elnec/lista_CIs_{k}.txt').read().split() for k in ('TEST','CMOS','HMOS')}
    J=[]
    for op,fk,lib,b,f in (('A','TEST','TAB74.LIB',1,'LS'),('B','CMOS','TAB40.LIB',1,'BE'),('C','HMOS','TAB74.LIB',2,'HC')):
        for n in [x.replace('74HC','74') for x in fa[fk]]+[x['nome'] for x in ls[lib] if not x['flags']&b]:
            if modelo(n): J.append((op,n,(n[:2]+f if op!='B' else 'CD'+n[:2])+n[2:].zfill(3)))
            else: print('sem modelo',op,n,end='; ')
    import collections; c=collections.Counter(); print(len(J)); orig={('A',n) for n in fa['TEST']}|{('B',n) for n in fa['CMOS']}|{('C',n.replace('HC','')) for n in fa['HMOS']}
    with Pool(2) as p:
        for op,n,r,t in p.imap_unordered(job,J,2):
            w='fairy' if (op,n) in orig else 'nova'; c[w,r]+=1
            if r!='TEST OK !': print(op,n,w,r,round(t,1),flush=True)
    print(c)
