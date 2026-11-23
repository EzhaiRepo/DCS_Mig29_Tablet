"""How manifest.json is serialised inside a pack ZIP (shared by unpack_packs.py and build_packs.py)."""
import json

# Formats seen in shipped packs. unpack_packs.py records which one a pack uses in layout.json.
FORMATS = [
    {'indent': 1, 'ensure_ascii': True, 'newline': '\n', 'final_newline': False},
    {'indent': 2, 'ensure_ascii': True, 'newline': '\n', 'final_newline': False},
    {'indent': 1, 'ensure_ascii': False, 'newline': '\n', 'final_newline': False},
    {'indent': 2, 'ensure_ascii': False, 'newline': '\n', 'final_newline': False},
    {'indent': 1, 'ensure_ascii': True, 'newline': '\r\n', 'final_newline': False},
    {'indent': 2, 'ensure_ascii': True, 'newline': '\r\n', 'final_newline': False},
    {'indent': 2, 'ensure_ascii': True, 'newline': '\n', 'final_newline': True},
    {'indent': 2, 'ensure_ascii': True, 'newline': '\r\n', 'final_newline': True},
    {'indent': None, 'ensure_ascii': True, 'newline': '\n', 'final_newline': False},
    {'indent': None, 'ensure_ascii': True, 'newline': '\n', 'final_newline': False, 'compact': True},
    {'indent': None, 'ensure_ascii': False, 'newline': '\n', 'final_newline': False, 'compact': True},
]


def dump_manifest(m, fmt):
    s = json.dumps(m, indent=fmt['indent'], ensure_ascii=fmt['ensure_ascii'],
                   separators=(',', ':') if fmt.get('compact') else None)
    if fmt['final_newline']:
        s += '\n'
    if fmt['newline'] != '\n':
        s = s.replace('\n', fmt['newline'])
    return s.encode('utf-8')
