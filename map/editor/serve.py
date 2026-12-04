"""배치 편집기 로컬 서버 — python3 map/editor/serve.py [포트]

- http://127.0.0.1:8765/editor/ 를 브라우저로 엶 (이 컴퓨터 안에서만 접속)
- map/ 폴더를 그대로 보여 주고, 아래 API만 파일을 씀
  GET  /api/places        csv_edited/place.csv → 장소 목록·구역
  GET  /api/layout        map/layout.json
  GET  /api/spots         csv_edited/spot.csv → spot 이름 목록 (SP16)
  POST /api/spots_add     새 spot 이름을 spot.csv의 장소 묶음 자리에 추가 (이전 파일은 map/backup/)
  POST /api/layout        map/layout.json 저장 (이전 파일은 map/backup/에 최근 20개)
  POST /api/compute       보낸 배치로 연결·검사 계산 (파일은 안 씀) + place_link 변경 미리 보기
  POST /api/write_links   보낸 배치로 계산해 csv_edited/place_link.csv에 씀 + 지도 그림 갱신
외부 라이브러리 없음. 끄기: Ctrl+C
"""
import json
import os
import sys
import time
import webbrowser
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

EDITOR = os.path.dirname(os.path.abspath(__file__))
MAP = os.path.dirname(EDITOR)
sys.path.insert(0, MAP)
import build_map  # noqa: E402  (map/build_map.py)

LAYOUT = os.path.join(MAP, 'layout.json')
BACKUP = os.path.join(MAP, 'backup')


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=MAP, **kwargs)

    def log_message(self, fmt, *args):  # 조용히
        pass

    def send_json(self, data, code=200):
        body = json.dumps(data, ensure_ascii=False).encode('utf-8')
        self.send_response(code)
        self.send_header('Content-Type', 'application/json; charset=utf-8')
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Cache-Control', 'no-store')
        self.end_headers()
        self.wfile.write(body)

    def read_json(self):
        n = int(self.headers.get('Content-Length', 0))
        return json.loads(self.rfile.read(n).decode('utf-8'))

    def end_headers(self):
        # 편집기 파일이 캐시되지 않게
        if not self.path.startswith('/api/'):
            self.send_header('Cache-Control', 'no-store')
        super().end_headers()

    def do_GET(self):
        try:
            if self.path == '/api/places':
                places, groups = build_map.read_places()
                return self.send_json({'places': places, 'groups': groups})
            if self.path == '/api/layout':
                return self.send_json(build_map.load_layout())
            if self.path == '/api/spots':
                return self.send_json({'spots': build_map.read_spots()})
            if self.path in ('/', '/editor'):
                self.send_response(302)
                self.send_header('Location', '/editor/')
                self.end_headers()
                return None
            return super().do_GET()
        except Exception as e:  # 편집기에 오류를 그대로 보여 줌
            return self.send_json({'error': str(e)}, 500)

    def do_POST(self):
        try:
            if self.path == '/api/layout':
                data = self.read_json()
                save_layout(data)
                return self.send_json({'ok': True, 'saved': time.strftime('%H:%M:%S')})
            if self.path == '/api/spots_add':
                rows = self.read_json().get('spots', [])
                added = build_map.add_spots(rows)
                return self.send_json({'added': added, 'spots': build_map.read_spots()})
            if self.path in ('/api/compute', '/api/write_links'):
                layout = self.read_json()
                places, groups = build_map.read_places()
                result = build_map.compute(layout, places)
                text, changes = build_map.plan_links(result, layout, places, groups)
                if self.path == '/api/write_links':
                    save_layout(layout)
                    build_map.write_links(text)
                    build_map.render(layout, places, result)
                return self.send_json({'result': result, 'changes': changes,
                                       'written': self.path == '/api/write_links'})
            return self.send_json({'error': 'unknown api'}, 404)
        except Exception as e:
            return self.send_json({'error': str(e)}, 500)


def save_layout(data):
    """저장 전에 이전 파일을 백업 (최근 20개만 남김)"""
    if not isinstance(data, dict) or 'places' not in data:
        raise ValueError('배치 형식이 아님')
    os.makedirs(BACKUP, exist_ok=True)
    if os.path.exists(LAYOUT):
        stamp = time.strftime('%Y%m%d_%H%M%S')
        os.replace(LAYOUT, os.path.join(BACKUP, f'layout_{stamp}.json'))
        old = sorted(f for f in os.listdir(BACKUP) if f.startswith('layout_'))
        for f in old[:-20]:
            os.remove(os.path.join(BACKUP, f))
    with open(LAYOUT, 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False, indent=1)


def main():
    nums = [a for a in sys.argv[1:] if a.isdigit()]
    port = int(nums[0]) if nums else 8765
    server = ThreadingHTTPServer(('127.0.0.1', port), Handler)
    url = f'http://127.0.0.1:{port}/editor/'
    print(f'배치 편집기: {url}  (끄기: Ctrl+C)')
    if '--no-open' not in sys.argv:
        webbrowser.open(url)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print('\n종료')


if __name__ == '__main__':
    main()
