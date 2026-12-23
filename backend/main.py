import json
import os
import secrets
import sqlite3
import uuid
from pathlib import Path
from typing import List, Optional

import uvicorn
from fastapi import Depends, FastAPI, File, Form, HTTPException, Query, Request, UploadFile, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field, ValidationError


DB_NAME = "rinks.db"
UPLOAD_DIR = Path("uploads/photos")
UPLOAD_DIR.mkdir(parents=True, exist_ok=True)


ADMIN_PASSWORD = os.getenv("ADMIN_PASSWORD", "admin123")
ACTIVE_TOKENS: set[str] = set()

MAX_PHOTO_SIZE = 5 * 1024 * 1024  # 5 МБ
MAX_PHOTOS_COUNT = 5
VALID_ICE_TYPES = {"indoor", "outdoor_artificial", "outdoor_natural"}
VALID_STATUSES = {"pending", "approved", "rejected"}

app = FastAPI(title="Катки Москвы API", version="1.0.0")


app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


app.mount("/uploads", StaticFiles(directory="uploads"), name="uploads")

security = HTTPBearer(auto_error=False)



class TariffItem(BaseModel):
    title: str = Field(..., min_length=1, max_length=150)
    price: int = Field(..., ge=0)
    unit: str = Field(default="сеанс", min_length=1, max_length=50)


class LoginRequest(BaseModel):
    password: str


class RinkUpdateRequest(BaseModel):
    name: Optional[str] = Field(None, min_length=1, max_length=200)
    address: Optional[str] = Field(None, min_length=1, max_length=300)
    lat: Optional[float] = Field(None, ge=-90, le=90)
    lon: Optional[float] = Field(None, ge=-180, le=180)
    description: Optional[str] = None
    ice_type: Optional[str] = None
    status: Optional[str] = None
    tariffs: Optional[List[TariffItem]] = None
    delete_photo_ids: Optional[List[int]] = None



def get_db():
    conn = sqlite3.connect(DB_NAME, check_same_thread=False)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON;")
    conn.create_function("LOWER_RU", 1, lambda s: s.lower() if s else "")
    try:
        yield conn
    finally:
        conn.close()


def verify_admin(credentials: Optional[HTTPAuthorizationCredentials] = Depends(security)):
    if not credentials or credentials.credentials not in ACTIVE_TOKENS:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Требуется авторизация администратора",
        )
    return credentials.credentials


def detect_image_extension(data: bytes) -> Optional[str]:

    if data.startswith(b"\xff\xd8\xff"):
        return ".jpg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return ".png"
    if len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return ".webp"
    return None


def make_photo_url(request: Request, file_path: str) -> str:
    base = str(request.base_url).rstrip("/")
    clean_path = file_path.lstrip("/")
    return f"{base}/{clean_path}"


def fetch_full_rink(conn: sqlite3.Connection, request: Request, rink_row: sqlite3.Row) -> dict:
    rink_id = rink_row["id"]

    photos_rows = conn.execute(
        "SELECT id, file_path, is_main FROM rink_photos WHERE rink_id = ? ORDER BY is_main DESC, id ASC",
        (rink_id,),
    ).fetchall()

    tariffs_rows = conn.execute(
        "SELECT id, title, price, unit FROM rink_tariffs WHERE rink_id = ? ORDER BY id ASC",
        (rink_id,),
    ).fetchall()

    return {
        "id": rink_row["id"],
        "name": rink_row["name"],
        "address": rink_row["address"],
        "lat": rink_row["lat"],
        "lon": rink_row["lon"],
        "description": rink_row["description"],
        "ice_type": rink_row["ice_type"],
        "status": rink_row["status"],
        "updated_at": rink_row["updated_at"],
        "photos": [
            {
                "id": p["id"],
                "url": make_photo_url(request, p["file_path"]),
                "is_main": bool(p["is_main"]),
            }
            for p in photos_rows
        ],
        "tariffs": [
            {
                "id": t["id"],
                "title": t["title"],
                "price": t["price"],
                "unit": t["unit"],
            }
            for t in tariffs_rows
        ],
    }




@app.get("/api/rinks")
def get_approved_rinks(
    request: Request,
    search: Optional[str] = Query(None, description="Поиск по названию или адресу"),
    ice_type: Optional[str] = Query(None, description="Фильтр: indoor, outdoor_artificial, outdoor_natural"),
    free_only: bool = Query(False, description="Только катки с бесплатным входом"),
    conn: sqlite3.Connection = Depends(get_db),
):
    query = """
        SELECT
            r.id, r.name, r.address, r.lat, r.lon, r.ice_type,
            (
                SELECT file_path FROM rink_photos
                WHERE rink_id = r.id
                ORDER BY is_main DESC, id ASC
                LIMIT 1
            ) AS main_photo_path,
            (
                SELECT MIN(price) FROM rink_tariffs
                WHERE rink_id = r.id
            ) AS min_price
        FROM rinks r
        WHERE r.status = 'approved'
    """
    params = []

    if search and search.strip():
        pattern = f"%{search.strip().lower()}%"
        query += " AND (LOWER_RU(r.name) LIKE ? OR LOWER_RU(r.address) LIKE ?)"
        params.extend([pattern, pattern])

    if ice_type:
        if ice_type not in VALID_ICE_TYPES:
            raise HTTPException(status_code=400, detail="Некорректный тип льда")
        query += " AND r.ice_type = ?"
        params.append(ice_type)

    if free_only:
        query += " AND EXISTS (SELECT 1 FROM rink_tariffs t WHERE t.rink_id = r.id AND t.price = 0)"

    query += " ORDER BY r.id ASC"
    rows = conn.execute(query, params).fetchall()

    return [
        {
            "id": row["id"],
            "name": row["name"],
            "address": row["address"],
            "lat": row["lat"],
            "lon": row["lon"],
            "ice_type": row["ice_type"],
            "main_photo_url": make_photo_url(request, row["main_photo_path"]) if row["main_photo_path"] else None,
            "min_price": row["min_price"],
        }
        for row in rows
    ]


@app.get("/api/rinks/{rink_id}")
def get_rink_details(
    rink_id: int,
    request: Request,
    conn: sqlite3.Connection = Depends(get_db),
):
    row = conn.execute(
        "SELECT * FROM rinks WHERE id = ? AND status = 'approved'",
        (rink_id,),
    ).fetchone()

    if not row:
        raise HTTPException(status_code=404, detail="Каток не найден")

    return fetch_full_rink(conn, request, row)


@app.post("/api/rinks/suggest", status_code=status.HTTP_201_CREATED)
async def suggest_rink(
    name: str = Form(...),
    address: str = Form(...),
    lat: float = Form(...),
    lon: float = Form(...),
    ice_type: str = Form(...),
    description: Optional[str] = Form(None),
    tariffs: str = Form("[]", description='JSON-массив: [{"title": "Вход", "price": 500, "unit": "сеанс"}]'),
    photos: List[UploadFile] = File(...),
    conn: sqlite3.Connection = Depends(get_db),
):

    ALLOWED_MIME_TYPES = {"image/jpeg", "image/png", "image/webp"}
    if ice_type not in VALID_ICE_TYPES:
        raise HTTPException(status_code=400, detail=f"ice_type должен быть одним из: {VALID_ICE_TYPES}")
    if not (-90 <= lat <= 90 and -180 <= lon <= 180):
        raise HTTPException(status_code=400, detail="Некорректные координаты")


    try:
        raw_tariffs = json.loads(tariffs)
        if not isinstance(raw_tariffs, list):
            raise ValueError("tariffs должен быть массивом")
        parsed_tariffs = [TariffItem(**item) for item in raw_tariffs]
    except (json.JSONDecodeError, ValidationError, ValueError) as e:
        raise HTTPException(status_code=400, detail=f"Ошибка в формате тарифов: {e}")


    if not (1 <= len(photos) <= MAX_PHOTOS_COUNT):
        raise HTTPException(status_code=400, detail=f"Загрузите от 1 до {MAX_PHOTOS_COUNT} фотографий")


    saved_paths: List[Path] = []
    try:
        for photo in photos:
            if photo.content_type not in ALLOWED_MIME_TYPES:
                raise HTTPException(
                    status_code=400,
                    detail=f"Недопустимый MIME-тип '{photo.content_type}'. Разрешены: image/jpeg, image/png, image/webp",
                )
            content = await photo.read()
            if len(content) > MAX_PHOTO_SIZE:
                raise HTTPException(status_code=400, detail="Размер одного фото не должен превышать 5 МБ")

            ext = detect_image_extension(content)
            if not ext:
                raise HTTPException(
                    status_code=400,
                    detail=f"Файл '{photo.filename}' не является допустимым изображением (JPG, PNG, WEBP)",
                )

            filename = f"{uuid.uuid4().hex}{ext}"
            file_path = UPLOAD_DIR / filename
            file_path.write_bytes(content)
            saved_paths.append(file_path)


        cursor = conn.cursor()
        cursor.execute(
            """
            INSERT INTO rinks (name, address, lat, lon, description, ice_type, status)
            VALUES (?, ?, ?, ?, ?, ?, 'pending')
            """,
            (name.strip(), address.strip(), lat, lon, description.strip() if description else None, ice_type),
        )
        rink_id = cursor.lastrowid

        for idx, path in enumerate(saved_paths):
            cursor.execute(
                "INSERT INTO rink_photos (rink_id, file_path, is_main) VALUES (?, ?, ?)",
                (rink_id, path.as_posix(), 1 if idx == 0 else 0),
            )

        for t in parsed_tariffs:
            cursor.execute(
                "INSERT INTO rink_tariffs (rink_id, title, price, unit) VALUES (?, ?, ?, ?)",
                (rink_id, t.title.strip(), t.price, t.unit.strip()),
            )

        conn.commit()
    except Exception:
        conn.rollback()

        for path in saved_paths:
            path.unlink(missing_ok=True)
        raise

    return {
        "id": rink_id,
        "status": "pending",
        "message": "Заявка успешно отправлена на проверку модератору",
    }




@app.post("/api/admin/login")
def admin_login(payload: LoginRequest):
    if not secrets.compare_digest(payload.password, ADMIN_PASSWORD):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Неверный пароль")

    token = secrets.token_urlsafe(32)
    ACTIVE_TOKENS.add(token)
    return {"access_token": token, "token_type": "bearer"}


@app.get("/api/admin/rinks", dependencies=[Depends(verify_admin)])
def admin_list_rinks(
    request: Request,
    rink_status: Optional[str] = Query(None, alias="status", description="pending, approved или rejected"),
    conn: sqlite3.Connection = Depends(get_db),
):
    if rink_status:
        if rink_status not in VALID_STATUSES:
            raise HTTPException(status_code=400, detail=f"status должен быть одним из: {VALID_STATUSES}")
        rows = conn.execute(
            "SELECT * FROM rinks WHERE status = ? ORDER BY updated_at DESC, id DESC",
            (rink_status,),
        ).fetchall()
    else:
        rows = conn.execute("SELECT * FROM rinks ORDER BY updated_at DESC, id DESC").fetchall()

    return [fetch_full_rink(conn, request, row) for row in rows]


@app.put("/api/admin/rinks/{rink_id}", dependencies=[Depends(verify_admin)])
def admin_update_rink(
    rink_id: int,
    payload: RinkUpdateRequest,
    request: Request,
    conn: sqlite3.Connection = Depends(get_db),
):
    existing = conn.execute("SELECT * FROM rinks WHERE id = ?", (rink_id,)).fetchone()
    if not existing:
        raise HTTPException(status_code=404, detail="Каток не найден")

    if payload.ice_type is not None and payload.ice_type not in VALID_ICE_TYPES:
        raise HTTPException(status_code=400, detail=f"Некорректный ice_type: {VALID_ICE_TYPES}")
    if payload.status is not None and payload.status not in VALID_STATUSES:
        raise HTTPException(status_code=400, detail=f"Некорректный status: {VALID_STATUSES}")

    updates = []
    params = []
    for field in ("name", "address", "lat", "lon", "description", "ice_type", "status"):
        val = getattr(payload, field)
        if val is not None:
            updates.append(f"{field} = ?")
            params.append(val.strip() if isinstance(val, str) else val)

    cursor = conn.cursor()
    if updates:
        updates.append("updated_at = CURRENT_TIMESTAMP")
        params.append(rink_id)
        cursor.execute(f"UPDATE rinks SET {', '.join(updates)} WHERE id = ?", params)


    if payload.tariffs is not None:
        cursor.execute("DELETE FROM rink_tariffs WHERE rink_id = ?", (rink_id,))
        for t in payload.tariffs:
            cursor.execute(
                "INSERT INTO rink_tariffs (rink_id, title, price, unit) VALUES (?, ?, ?, ?)",
                (rink_id, t.title.strip(), t.price, t.unit.strip()),
            )


    if payload.delete_photo_ids:
        placeholders = ",".join("?" for _ in payload.delete_photo_ids)
        photo_rows = cursor.execute(
            f"SELECT id, file_path FROM rink_photos WHERE rink_id = ? AND id IN ({placeholders})",
            [rink_id, *payload.delete_photo_ids],
        ).fetchall()

        for p in photo_rows:
            Path(p["file_path"]).unlink(missing_ok=True)
            cursor.execute("DELETE FROM rink_photos WHERE id = ?", (p["id"],))


        has_main = cursor.execute(
            "SELECT 1 FROM rink_photos WHERE rink_id = ? AND is_main = 1", (rink_id,)
        ).fetchone()
        if not has_main:
            first_photo = cursor.execute(
                "SELECT id FROM rink_photos WHERE rink_id = ? ORDER BY id ASC LIMIT 1", (rink_id,)
            ).fetchone()
            if first_photo:
                cursor.execute("UPDATE rink_photos SET is_main = 1 WHERE id = ?", (first_photo["id"],))

    conn.commit()
    updated_row = conn.execute("SELECT * FROM rinks WHERE id = ?", (rink_id,)).fetchone()
    return fetch_full_rink(conn, request, updated_row)


@app.delete("/api/admin/rinks/{rink_id}", dependencies=[Depends(verify_admin)])
def admin_delete_rink(
    rink_id: int,
    conn: sqlite3.Connection = Depends(get_db),
):
    existing = conn.execute("SELECT id FROM rinks WHERE id = ?", (rink_id,)).fetchone()
    if not existing:
        raise HTTPException(status_code=404, detail="Каток не найден")

    photos = conn.execute("SELECT file_path FROM rink_photos WHERE rink_id = ?", (rink_id,)).fetchall()
    conn.execute("DELETE FROM rinks WHERE id = ?", (rink_id,))
    conn.commit()


    for p in photos:
        Path(p["file_path"]).unlink(missing_ok=True)

    return {"detail": f"Каток #{rink_id} и его фотографии удалены"}

@app.post("/api/admin/rinks/{rink_id}/photos", dependencies=[Depends(verify_admin)])
async def admin_add_rink_photos(
    rink_id: int,
    request: Request,
    photos: List[UploadFile] = File(...),
    conn: sqlite3.Connection = Depends(get_db),
):
    existing = conn.execute("SELECT * FROM rinks WHERE id = ?", (rink_id,)).fetchone()
    if not existing:
        raise HTTPException(status_code=404, detail="Каток не найден")

    current_cnt = conn.execute(
        "SELECT COUNT(*) AS cnt FROM rink_photos WHERE rink_id = ?", (rink_id,)
    ).fetchone()["cnt"]
    if current_cnt + len(photos) > MAX_PHOTOS_COUNT:
        raise HTTPException(
            status_code=400,
            detail=f"У катка не может быть больше {MAX_PHOTOS_COUNT} фото (сейчас {current_cnt})",
        )

    has_main = conn.execute(
        "SELECT 1 FROM rink_photos WHERE rink_id = ? AND is_main = 1", (rink_id,)
    ).fetchone()

    saved_paths: List[Path] = []
    try:
        UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
        for photo in photos:
            content = await photo.read()
            if len(content) > MAX_PHOTO_SIZE:
                raise HTTPException(status_code=400, detail="Размер фото не должен превышать 5 МБ")

            ext = detect_image_extension(content)
            if not ext:
                raise HTTPException(status_code=400, detail="Допустимы только JPG, PNG и WEBP")

            file_path = UPLOAD_DIR / f"{uuid.uuid4().hex}{ext}"
            file_path.write_bytes(content)
            saved_paths.append(file_path)

            is_main = 0 if has_main else 1
            has_main = True
            conn.execute(
                "INSERT INTO rink_photos (rink_id, file_path, is_main) VALUES (?, ?, ?)",
                (rink_id, file_path.as_posix(), is_main),
            )

        conn.execute("UPDATE rinks SET updated_at = CURRENT_TIMESTAMP WHERE id = ?", (rink_id,))
        conn.commit()
    except Exception:
        conn.rollback()
        for p in saved_paths:
            p.unlink(missing_ok=True)
        raise

    updated_row = conn.execute("SELECT * FROM rinks WHERE id = ?", (rink_id,)).fetchone()
    return fetch_full_rink(conn, request, updated_row)

if __name__ == "__main__":
    uvicorn.run(
        "main:app",
        host="0.0.0.0",
        port=8000,
        reload=True,
        proxy_headers=True,
        forwarded_allow_ips="*",
    )