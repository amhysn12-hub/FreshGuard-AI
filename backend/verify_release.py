"""Isolated Windows release test. Run from backend with the backend Python."""
from pathlib import Path
import tempfile, os, sys, subprocess, secrets, socket
from sqlalchemy import create_engine, URL, text
from migrations.install_empty import install
from psycopg import sql


def main():
    pg = Path(os.environ.get('FG_PG_BIN', 'C:\\Program Files\\PostgreSQL\\18\\bin'))
    if not Path('../frontend/.dart_tool/package_config.json').exists():
        raise SystemExit('Run flutter pub get in frontend before the database tests')
    if os.getenv('PGOPTIONS') or os.getenv('FG_TEST_SCHEMA'):
        raise SystemExit('Remove PGOPTIONS and FG_TEST_SCHEMA from this test shell first')

    def run(cmd, *args, **kw):
        return subprocess.run([str(pg / (cmd + '.exe')), *args], check=True, **kw)
    with socket.socket() as s:
        s.bind(('127.0.0.1', 0))
        port = s.getsockname()[1]
    pw = secrets.token_hex(26)
    env = dict(os.environ, DB_PORT=str(port), DB_PASSWORD=secrets.token_hex(25), DB_HOST='127.0.0.1', DB_NAME='freshguard_db', DB_USER='freshguard_app', PYTHONDONTWRITEBYTECODE='1')
    with tempfile.TemporaryDirectory(prefix='fg-release-check-') as tmp:
        data = Path(tmp) / 'db'
        secret = Path(tmp) / 'init'
        secret.write_text(pw)
        run('initdb', '-D', data, '-U', 'postgres', '-A', 'scram-sha-256', '--pwfile=' + str(secret), '--locale=C', '-E', 'UTF8', stdout=subprocess.DEVNULL)
        run('pg_ctl', '-D', data, '-l', Path(tmp) / 'pg.log', '-o', f'-p {port} -h 127.0.0.1', '-w', 'start')
        try:
            url = URL.create('postgresql+psycopg', username='postgres', host='127.0.0.1', port=port, database='postgres', password=pw)
            root = create_engine(url, isolation_level='AUTOCOMMIT', hide_parameters=True)
            with root.connect() as c:
                c.exec_driver_sql('CREATE DATABASE freshguard_db')
                c.exec_driver_sql('REVOKE ALL ON DATABASE freshguard_db FROM PUBLIC')
                with c.connection.cursor() as cur:
                    cur.execute(sql.SQL('CREATE ROLE freshguard_app LOGIN PASSWORD {}').format(sql.Literal(env['DB_PASSWORD'])))
                c.exec_driver_sql('GRANT CONNECT ON DATABASE freshguard_db TO freshguard_app')
            root.dispose()
            admin = create_engine(url.set(database='freshguard_db'), hide_parameters=True)
            install(admin)
            with admin.connect() as c:
                print('revision', c.scalar(text('select version_num from migration_meta.alembic_version')), flush=True)
            try:
                install(admin)
            except RuntimeError as err:
                print('repeat refused:', err, flush=True)
            else:
                raise AssertionError()
            import urllib.request, json, time
            with socket.socket() as s:
                s.bind(('127.0.0.1', 0))
                webport = s.getsockname()[1]
            server = subprocess.Popen([sys.executable, '-B', '-m', 'uvicorn', 'app.main:app', '--host', '127.0.0.1', '--port', str(webport)], env=env)
            try:
                for _ in range(45):
                    try:
                        health = json.load(urllib.request.urlopen(f'http://127.0.0.1:{webport}/health', timeout=3))
                        if health != {'status': 'ok', 'database': 'connected'}:
                            raise RuntimeError(health)
                        print(health)
                        break
                    except OSError:
                        time.sleep(1)
                else:
                    raise RuntimeError('health check timed out')
                spec = json.load(urllib.request.urlopen(f'http://127.0.0.1:{webport}/openapi.json'))
                print('routes', sum(map(len, spec['paths'].values())))
                if spec != json.loads(Path('../docs/api/openapi.json').read_text(encoding='utf8')):
                    raise RuntimeError('Regenerate the OpenAPI contract')
            finally:
                server.terminate()
                server.wait(timeout=20)

            def test(args, e):
                return subprocess.run([sys.executable, '-B', '-m', 'pytest', '-q', '--tb=short', '--disable-warnings', '-p', 'no:cacheprovider', *args], env=e, timeout=420).returncode
            ret = test(['tests', '--ignore=tests/test_import_race.py'], env)
            os.environ.update(env)
            from tests.isolated_imports import isolated
            with isolated(admin) as result:
                extra = result
                ret += test(['tests/test_import_race.py'], extra)
            admin.dispose()
            sys.exit(ret)
        finally:
            run('pg_ctl', '-D', data, '-m', 'fast', '-w', 'stop')


if __name__ == "__main__":
    main()
