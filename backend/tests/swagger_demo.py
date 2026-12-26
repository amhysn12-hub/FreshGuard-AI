"""Local, disposable Swagger UI run. No fixtures committed or mounted by app.main."""
from contextlib import contextmanager
from datetime import timedelta
from threading import Lock
import json

from fastapi.openapi.docs import get_swagger_ui_html
from fastapi.responses import HTMLResponse
from sqlalchemy.orm import Session
import uvicorn

from app.api.auth import database
from app.database.connection import engine
from app.main import app
from app.services import auth
from tests.test_auth import registration

SCRIPT = """
<button id="run" style="padding:12px">Run Swagger registration and session checks</button>
<pre id="report" style="font-size:16px"></pre>
<script>
document.getElementById('run').onclick = async function(){
 this.disabled=true;
 const report=document.getElementById('report');
 try {
  const spec=ui.specSelectors.specJson().toJS();
  const input=REGISTRATION;
  const login={email:input.email,password:input.password};
  let count=0;
  async function check(name,status,body,token,lang='en',minutes=0){
    const path='/auth/'+name;
    const method=name==='me'?'get':'post';
    const operationId=spec.paths[path][method].operationId;
    const headers={'Accept-Language':lang,'X-Demo-Minutes':String(minutes)};
    if(token) headers.Authorization='Bearer '+token;
    const response=await ui.fn.execute({
      spec, operationId, baseDoc:location.origin+'/openapi.json',
      requestBody:body, requestContentType:'application/json',
      requestInterceptor:req=>{Object.assign(req.headers,headers);return req}
    }).catch(e=>{if(e.response)return e.response;throw e});
    report.textContent+=name+' '+response.status+' (expected '+status+') '+lang+' / '+minutes+' min\\n';
    if(response.status!==status) throw Error('Unexpected response');
    if(status>=400 && response.headers['content-language']!==lang)throw Error('Language mismatch');
    count++;
    return response.body;
  }
  await check('me',401);
  await check('logout',401);
  await check('register',422,{...input,phone:'07912345678'},null,'ar');
  await check('register',422,{...input,email:'bad'});
  await check('register',422,{...input,password:'Short1'});
  await check('register',422,{...input,registry:{...input.registry,first_name:'Other'}});
  for(const bad of REJECTIONS)await check('register',422,bad);
  await check('register',201,input);
  await check('register',409,input,null,'ar');
  await check('login',401,{...login,password:'DifferentPass234'},null,'ar');
  const first=await check('login',200,login);
  const second=await check('login',200,login);
  await check('me',200,null,first.access_token);
  await check('me',401,null,first.access_token,'ar',16);
  const renew=await check('refresh',200,{refresh_token:first.refresh_token},null,'en',16);
  await check('me',200,null,renew.access_token,'en',16);
  await check('logout',204,null,renew.access_token,'en',16);
  await check('me',401,null,renew.access_token,'ar',16);
  await check('refresh',401,{refresh_token:renew.refresh_token},null,'en',16);
  await check('me',200,null,second.access_token);
  await check('refresh',401,{refresh_token:second.refresh_token},null,'ar',10081);
  report.textContent+='PASS '+count;
 } catch(e) {report.textContent+='STOP '+e.message.slice(0,110)}
}
</script>
"""


@contextmanager
def demo():
    original = auth.now
    lock = Lock()
    with engine.connect() as conn, conn.begin() as outer:
        from fastapi import Request

        def isolated(request: Request):
            with lock, Session(conn, join_transaction_mode="create_savepoint") as db:
                offset = int(request.headers.get("x-demo-minutes", 0))
                auth.now = lambda: original() + timedelta(minutes=offset)
                try:
                    yield db
                finally:
                    auth.now = original

        @app.get("/demo", include_in_schema=False)
        def page():
            page = get_swagger_ui_html(openapi_url="/openapi.json", title="5D Swagger checks",
                                       swagger_ui_parameters={"validatorUrl": None}).body.decode()
            script = SCRIPT.replace("REGISTRATION", json.dumps(registration())).replace(
                "REJECTIONS", json.dumps([registration("FGJO90"+str(i)) for i in [1, 2, 3]]))
            return HTMLResponse(page.replace('<div id="swagger-ui"></div>', '<div id="panel"></div>'
                                '<div id="swagger-ui"></div>').replace("</body>", script +
                                "<script>document.getElementById('panel').append("
                                "document.getElementById('run'),document.getElementById('report'))</script></body>"))

        app.dependency_overrides[database] = isolated
        try:
            yield
        finally:
            app.dependency_overrides.pop(database)
            outer.rollback()


if __name__ == "__main__":
    with demo():
        uvicorn.run(app, host="127.0.0.1", port=8054, access_log=False)
