import re

txt = open('out.log', encoding='utf-8', errors='replace').read()
blocks = re.split(r'\n(?=\d\d:\d\d \+\d+)', txt)
out = [b.strip() for b in blocks if '[E]' in b or 'EXCEPTION' in b or 'Error' in b]
msg_all = '\n\n=====\n\n'.join(out)
print(msg_all[:6000])
chunks = [msg_all[i:i + 900] for i in range(0, min(len(msg_all), 9000), 900)]
for c in chunks:
    c = c.replace('%', '%25').replace('\r', ' ').replace('\n', ' | ')
    print('::error title=DBG::' + c)
