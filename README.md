# Central de Documentos · FAF

Gera os documentos da Federação Alagoana de Futebol no papel timbrado oficial (fonte Prometo), em PDF ou Word:
ofício, escala de oficiais de partida, escala da arbitragem, tabela detalhada e comunicado/convocação.

**Site:** https://fafalagoas.github.io/documentos/

## Como funciona

| Parte | Onde roda | O que faz |
|---|---|---|
| Site (`index.html`) | GitHub Pages | Formulários, prévia A4, geração do PDF/Word no navegador |
| Jogos | Supabase do Urano, só leitura | Mesmas funções do credenciamento (`credenciamento_competicoes`, `credenciamento_jogos`) |
| Numeração e arquivo | Supabase do Urano (`supabase/documentos.sql`) | Número de ofício por setor e ano (reserva atômica) e cópia de todo PDF gerado |

## Instalar o backend

1. Abrir `supabase/documentos.sql`, trocar `TROQUE-ESTA-SENHA` pela senha da central.
2. Rodar o arquivo no SQL Editor do Supabase do Urano.
3. No site, digitar a senha na seção "Arquivo" (fica salva no navegador).

## Segurança

- A chave do Supabase no código é a **publishable** (pública).
- As tabelas `documentos_*` têm RLS ligado e nenhuma política: só as funções acessam, e todas exigem a senha (guardada com bcrypt).
- Nenhuma senha está neste repositório.

## Fonte

A Prometo aqui é a versão Trial (licença de uso pessoal). Para uso oficial, a FAF deve ter a licença comercial.
