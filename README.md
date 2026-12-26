# Fresh Guard AI

[Flutter app](frontend) · [FastAPI and PostgreSQL](backend) · [Classification and segmentation](ai) · [Download weights and images](https://github.com/amhysn12-hub/FreshGuard-AI/releases/tag/freshguard-5g-report)

Fresh Guard is a bilingual Android prototype for fruit traders. Phase 5G connects registration, sessions and export offers to PostgreSQL. Drafts, import requests, notifications and shipment demonstrations still use local memory. Camera inference, video simulation and refrigeration control are outside this build.

## دليل الفريق للتقرير

- [دفاتر تدريب التفاح](ai/apple/coding) و[نتائج التقييم](ai/apple/saved_models)
- [دفاتر تدريب الموز](ai/banana/coding) و[نتائج CNN](ai/banana/cnn_checkpoints) و[نتائج التعلم بالنقل](ai/banana/transfer_checkpoints)
- [دفاتر فصل الثمار](ai/segmentation) و[دليل البيانات والأوزان](ai/README.md)
- [ملف التجار التجريبيين](docs/outputs/phase-5b/FreshGuard-Registry.xlsx) و[ترحيلات قاعدة البيانات](backend/migrations/versions)
- [اختبارات الخادم](backend/tests) و[اختبارات Flutter](frontend/test) و[اختبارات المحاكي](frontend/integration_test)

حمّل ملفات الأوزان والصور من قسم Releases. فكّ ضغطها داخل مجلد ai مع دمج المجلدات المتطابقة. يحتوي المستودع على الأكواد والنتائج، ولا يشمل تنزيل الكود وحده ملفات الإصدار الكبيرة.

## Local demo

Use Python 3.12 and PostgreSQL on the development machine. In a new virtual environment, run `python -m pip install -e ".[test]"` from `backend`. Use a dedicated empty local database named `freshguard_db`, a restricted login role named `freshguard_app` with CONNECT, and a local `.env` based on `.env.example`. Keep all credentials private.

On a fresh PostgreSQL instance with a local administrator, run these one-time steps in order from `backend`. Each setup script prompts for the local administrator password. Use an isolated test database for tests and disposable demo identities.

```sh
python -m migrations.bootstrap_reference
python -m migrations.apply_registry
python -m migrations.apply_accounts
python -m migrations.apply_auth
python -m migrations.apply_offers
python -m uvicorn app.main:app --host 127.0.0.1 --port 8000
```

Open the [local API docs](http://127.0.0.1:8000/docs). With an Android emulator running, run `flutter pub get` then `flutter run` from `frontend`. The debug build uses the emulator host alias `10.0.2.2:8000`. Register with one eligible synthetic identity and matching business from the workbook, plus a unique test email, mobile and password. Sign in by email. Use a second account to view the first trader's published offers.

The bundled Cairo font includes its [Open Font License](frontend/assets/fonts/OFL.txt).
