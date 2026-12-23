<div align="center">

# ❄️ Катки России (Зима+)

**Кроссплатформенное мобильное приложение для поиска, фильтрации и модерации ледовых площадок**

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-009688?style=for-the-badge&logo=fastapi&logoColor=white)
![Python](https://img.shields.io/badge/Python-3.13-3776AB?style=for-the-badge&logo=python&logoColor=white)
![SQLite](https://img.shields.io/badge/SQLite-003B57?style=for-the-badge&logo=sqlite&logoColor=white)

[⬇️ Скачать Android APK (v1.0.0)](https://github.com/Showy606/katki-rossii/releases/latest) • [🚀 Запуск проекта](#-локальный-запуск)

</div>

---

## ✨ Возможности

- **Интерактивная карта (Яндекс Карты):** кластеризация меток, геолокация, расчёт расстояния и обновление базы в один клик.
- **Каталог и фильтры:** мгновенный поиск по названию и городу, фильтры («Бесплатные», «Крытые», искусственный и натуральный лёд), сортировка.
- **Подробные карточки:** фотографии, описание, расписание и тарифы, кнопка «Построить маршрут» и добавление в «Избранное».
- **Раздел «Зима+»:** статистика базы, подбор случайного или ближайшего катка, переключение светлой/тёмной темы и эффект снегопада.
- **Заявки и модерация:** пользователи могут предложить новый каток (точка на мини-карте, тарифы, автосжатие фото `≤ 1600 px`), а модератор проверяет заявки через защищённую панель (Bearer-токен).

---


## 🛠 Стек технологий

| Слой | Технологии |
| :--- | :--- |
| **Мобильный клиент** | Flutter, Dart, Яндекс MapKit, Dio, `image_picker` |
| **Серверная часть** | Python 3.13, FastAPI, Uvicorn, Pydantic |
| **База данных и медиа** | SQLite (`rinks.db`), локальное хранилище фото (`uploads/photos`) |
| **Удалённый доступ** | HTTPS-туннель CloudPub (`--proxy-headers`) |

---

## 🚀 Локальный запуск

### 1. Сервер (FastAPI)

```bash
cd backend
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt

# Задайте пароль администратора и запустите сервер
set ADMIN_PASSWORD=your_secure_password
uvicorn main:app --host 0.0.0.0 --port 8000