"""Lê os jogos das páginas de campeonato de fafalagoas.com.br e grava jogos.json.
Roda no GitHub Actions (ver .github/workflows/jogos.yml). Só leitura do site público."""
import html, json, re, sys, time, urllib.request
from datetime import datetime, timezone

BASE = 'https://www.fafalagoas.com.br'

def get(url):
    for t in range(3):
        try:
            req = urllib.request.Request(url, headers={'User-Agent': 'CentralDocumentosFAF/1.0'})
            return urllib.request.urlopen(req, timeout=40).read().decode('utf-8', 'ignore')
        except Exception as e:
            if t == 2: raise
            time.sleep(3)

def txt(s):
    return re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', s))).strip()

def jogos_da_fase(page, fase_nome):
    out, rodada = [], ''
    # percorre títulos de rodada e cartões de jogo na ordem em que aparecem
    for m in re.finditer(r'<h5[^>]*>(.*?)</h5>|<article class="match-item.*?</article>', page, re.S):
        if m.group(1) is not None:
            rodada = txt(m.group(1)); continue
        a = m.group(0)
        times = [txt(x) for x in re.findall(r'<span class="team-name[^"]*"[^>]*>(.*?)</span>', a, re.S)]
        if len(times) < 2:
            times = [txt(x) for x in re.findall(r'class="team team-(?:home|away)".*?<span[^>]*>(.*?)</span>', a, re.S)]
        info = re.search(r'([A-Z]{3}),\s*(\d{2}/\d{2}/\d{4})\s*•\s*([0-9h:]+)?\s*•?\s*([^<]*)', txt(a))
        alt = re.search(r'(\d+)\s+Altera', txt(a))
        jid = re.search(r'/jogo\?id=\d+&(?:amp;)?jogo=(\d+)', a)
        if len(times) >= 2:
            out.append({'rodada': rodada if re.search(r'\d', rodada) else '', 'fase': fase_nome,
                        'data': info.group(2) if info else '', 'hora': (info.group(3) or '').replace('h', ':') if info else '',
                        'mandante': times[0], 'visitante': times[1], 'estadio': re.sub(r'\s*(veja como foi|ver detalhes|ingressos?).*$', '', info.group(4).strip(), flags=re.I) if info else '',
                        'alteracoes': int(alt.group(1)) if alt else 0, 'id': jid.group(1) if jid else ''})
    return out

def main():
    home = get(BASE + '/')
    slugs = sorted(set(re.findall(r'href="(?:https?://(?:www\.)?fafalagoas\.com\.br)?(/campeonato/[a-z0-9\-]+)"', home)))
    comps = []
    for slug in slugs:
        p = get(BASE + slug)
        nome = txt(re.search(r'<h1[^>]*>(.*?)</h1>', p, re.S).group(1)) if re.search(r'<h1[^>]*>(.*?)</h1>', p, re.S) else slug
        fases = re.findall(r'href="\?ID=(\d+)&(?:amp;)?fase=(\d+)"[^>]*>\s*(.*?)\s*</a>', p, re.S)
        jogos = []
        for cid, fid, fnome in fases:
            jogos += jogos_da_fase(get(f'{BASE}{slug}?ID={cid}&fase={fid}'), txt(fnome))
        nome = re.sub(r'\s*/\s*', ' ', nome)
        ano = re.search(r'(20\d\d)', nome) or re.search(r'(20\d\d)', slug)
        comps.append({'id': slug.split('/')[-1], 'nome': nome, 'temporada': int(ano.group(1)) if ano else None, 'jogos': jogos})
        print(f'{nome}: {len(fases)} fases, {len(jogos)} jogos', file=sys.stderr)
    if not any(c['jogos'] for c in comps):
        sys.exit('nenhum jogo lido; mantendo o arquivo anterior')
    try:
        if json.load(open('jogos.json', encoding='utf-8')).get('competicoes') == comps:
            print('sem mudanças nos jogos', file=sys.stderr); return
    except (OSError, ValueError):
        pass
    json.dump({'atualizado': datetime.now(timezone.utc).isoformat(timespec='minutes'), 'fonte': BASE, 'competicoes': comps},
              open('jogos.json', 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))

if __name__ == '__main__':
    main()
