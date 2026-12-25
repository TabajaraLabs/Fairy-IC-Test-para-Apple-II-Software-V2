# Fairy IC-Test para Apple II — Software V2

**VERSION 2.1 EXPANDED BY TABAJARA LABS** — software novo para a placa **Fairy / Yih-Lung "Universal I.C. Tester" (IC TEST CARD, 1984)** para Apple II, II Plus e IIe.

O programa original (disquete DOS 3.3, protegido contra cópia) foi preservado intacto em `original/`. A versão 2.1 roda pelo **ProDOS** (disco rígido, CompactFlash/CFFA, BOOTI…) num Apple II de 64K, mantém o programa original e o copyright do fabricante em todas as telas e acrescenta:

- **Todas as travas neutralizadas**: o checksum da tela de texto e a comparação do copyright, que faziam o programa falhar fora do disquete original.
- **CIs novos dentro das opções originais**, com os [vetores livres da Tabajara Labs](https://github.com/TabajaraLabs/beeprog-novos-vetores-de-teste-de-integrados), feitos a partir de datasheets:
  | Opção | Original | Acrescentados | Total |
  |---|---|---|---|
  | A — TTL 54/74 | 158 | 130 | **288** |
  | B — CMOS 40/45 | 68 | 54 | **122** |
  | C — HCMOS 74HC | 49 | 156 | **205** |
- **Opção E — TABAJARA LIBRARY**: 472 testes que mostram **qual pino falhou**. Inclui 555, 556, 1489, 8T95–98, 81LS95–98 e CIs da Intel (8205, 8216, 8282…).
- **Busca Ctrl-S rápida**: 4 a 7 s por CI, também nos CIs novos. Famílias que o original recusa (74F, 74ALS…) passam a ser testadas pelo número.
- **Opção D — MEMORY (RAM)**: a opção "Memory" anunciada no manual de 1984, que nunca foi entregue. Testa 2114, 2147, 4164, 41256, 4416, 4464, e 6116/6264 com um adaptador (74HC574). Mostra na tela onde colocar a memória no soquete.
- **ICTDIAG**: diagnóstico da placa (soquete, comparadores, chaves de alimentação).
- **Bootável**: ProDOS 2.4.3 + Bitsy Bye, em disquetes de 140 KB ou num volume de 800 KB.
- **Manual restaurado** em A5, no visual da impressão original, com a nova seção (V) da versão 2.1.

## Como usar

1. Escolha em `nova_versao/`:
   - `IC_Tester_v14_completo_800K.po`: tudo num volume só, para CFFA, BOOTI, Floppy Emu e emuladores;
   - `IC_Tester_v14_disco1_TTL_HC.po` (opções A, C, D, E) e `IC_Tester_v14_disco2_CMOS.po` (B, D, E): disquetes de 5,25". Podem ser trocados no drive.

   As três imagens são bootáveis e devem entrar direto no menu (**o boot ainda não foi testado num Apple real**). Q sai para o Bitsy Bye.
2. Também dá para copiar os arquivos de `nova_versao/arquivos_v14/` para um diretório ProDOS e executar `ICTESTER.SYSTEM`.
3. Escolha A, B, C, D ou E e informe o slot da placa.

O resto da operação é igual ao manual original. Veja `manual/Fairy_IC_Test_Card_Manual_v4.pdf`.

## Organização

| Pasta | Conteúdo |
|---|---|
| `original/` | disquete original da Fairy (DOS 3.3, nunca alterado), o disco REDSTONE IC TESTER e o disco oficial do ProDOS 2.4.3 (fonte do boot das imagens) |
| `nova_versao/` | versão atual (v14): três imagens ProDOS bootáveis e os arquivos soltos (`arquivos_v14/`) |
| `nova_versao/arquivo/` | versões anteriores (v1 a v13), guardadas como histórico |
| `analise/fonte/` | fontes 6502 (ca65): carregador, gancho, motor de vetores, teste de RAM, diagnóstico |
| `analise/ferramentas/` | ferramentas Python: leitores DOS 3.3/ProDOS, gerador de imagem .po, conversor de vetores, simuladores da placa (py65) |
| `analise/` | desmontagens anotadas, notas de hardware, travas, comparação com o Elnec, resultados de bancada |
| `manual/` | manuais em PDF e os geradores |
| `LEIA-ME_v23.md` e `.pdf` | diário técnico do projeto (versão atual) |

Em cada diretório fica **só a versão mais nova** de cada arquivo. As versões anteriores ficam
em um subdiretório `arquivo/` dentro do próprio diretório (por exemplo `analise/fonte/arquivo/`,
`manual/arquivo/` e `arquivo/` na raiz, com os LEIA-ME v1 a v22). Os LEIA-ME antigos citam a pasta
de imagens pelo nome antigo, `patch/`, hoje `nova_versao/`.

O manual é gerado por `manual/build_manual_v5.py`, que usa o texto e os desenhos de
`manual/arquivo/build_manual_v2.py`.

## Estado

As versões até a v10 foram testadas num Apple IIe real. As v11 a v14 (teste de RAM, disco bootável, biblioteca nova e opção E) **só passaram no simulador**. Se um CI bom reprovar, desconfie primeiro do teste, compare com a opção E e abra uma *issue*.

## Créditos

- Placa e software originais: **Yih-Lung Enterprises Co., Ltd.** (Fairy), 1984. O copyright do fabricante aparece em todas as telas.
- Padrões de teste acrescentados: vetores livres da **Tabajara Labs** v1.05 (CC BY 4.0). Seis CIs (7478, 74123, 4054, 4521, 4538, 40123) ainda usam padrões convertidos das bibliotecas do programador **Elnec**, como nas versões até a v13.
- Fotos da placa no manual: **AppleBox / J.E.H. Walsh** (applefritter.com).
- Versão 2.1: **Tabajara Labs** — [tabalabs.com.br](https://tabalabs.com.br), 2026.

## Licença

Conteúdo original sob **CC BY‑NC 4.0**: uso livre, inclusive em outros projetos, **desde que citada a origem (Tabajara Labs)** e **sem fins comerciais**. Detalhes em [`LICENCA.md`](LICENCA.md); texto legal em `LICENSE`. Material de terceiros mantém as licenças originais.
