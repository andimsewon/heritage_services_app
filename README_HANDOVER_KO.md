# 인수인계 README

이 문서는 `heritage_services_app` 프로젝트를 후임 개발자나 운영 담당자에게 넘기기 위한 단일 기준 문서다.  
저장소 안에 배포 문서, 구조 문서, 서버 문서가 여러 개 흩어져 있어 실제 동작을 한 번에 파악하기 어렵기 때문에, 이 문서는 현재 코드 기준의 구조, 데이터 흐름, 배포 방식, 운영 포인트, 주의사항을 한글로 통합 정리한다.

주의:
- 아래 내용은 요청받은 아키텍처 설명을 반영하되, 실제 저장소 코드와 다른 부분은 반드시 구분해서 적었다.
- 인수인계 시 가장 중요한 기준은 "문서상 설계"가 아니라 "지금 코드가 실제로 어떻게 동작하는가"다.

---

## 1. 프로젝트 개요

이 프로젝트는 크게 두 축으로 구성된다.

1. Flutter 기반 클라이언트 앱
- 경로: `my_cross_app/`
- 웹 배포를 기준으로 사용되며, 문화유산 조회, 상세 정보 확인, 사진 업로드, 손상 조사, AI 손상 탐지 결과 확인 기능을 제공한다.
- 일부 데이터는 Firebase와 직접 통신한다.

2. FastAPI 기반 백엔드 서버
- 경로: `server/`
- 문화유산청 Open API 프록시
- AI 손상 탐지 추론 API
- Firebase Storage 이미지 프록시

운영 배포는 Docker Compose 기준으로 구성되어 있으며, Nginx가 웹 정적 파일을 제공하고 FastAPI로 요청을 프록시한다.

---

## 2. 저장소 핵심 구조

```text
heritage_services_app/
├─ my_cross_app/                  # Flutter 앱
│  ├─ lib/
│  │  ├─ core/
│  │  │  ├─ config/env.dart       # 웹/모바일 API 베이스 URL 결정
│  │  │  ├─ services/             # Firebase, AI 호출, 업로드 등
│  │  │  └─ utils/image_url_helper.dart
│  │  ├─ features/
│  │  │  ├─ heritage_list/        # 문화유산 목록
│  │  │  └─ heritage_detail/      # 문화유산 상세 / 조사 화면
│  │  └─ main.dart
│  ├─ web/
│  ├─ Dockerfile
│  └─ firebase.json
├─ server/                        # FastAPI 서버
│  ├─ main.py                     # 앱 엔트리포인트
│  ├─ common/
│  │  ├─ config.py                # 앱/CORS 설정
│  │  └─ middleware.py
│  ├─ heritage/
│  │  ├─ router.py
│  │  ├─ service.py               # 문화유산청 Open API XML 호출
│  │  └─ utils.py
│  ├─ ai/
│  │  ├─ router.py
│  │  ├─ service.py               # 손상 탐지 추론
│  │  ├─ loader.py                # 모델 파일 탐색/로딩
│  │  ├─ model.py                 # Custom DETA 래퍼
│  │  └─ README_MODEL.md
│  ├─ image/
│  │  ├─ router.py                # Firebase 이미지 프록시
│  │  └─ cache_manager.py         # 디스크 캐시
│  ├─ Dockerfile
│  └─ requirements.txt
├─ nginx.conf                     # 웹/Nginx 프록시 설정
├─ docker-compose.yml             # 통합 배포 구성
└─ deploy.sh / scripts/           # 배포 보조 스크립트
```

---

## 3. 전체 시스템 구조

요청하신 DIAGRAM 1을 기준으로 설명하면 아래와 같다.

### 3.1 목표 구조

- 사용자
  - Nginx 접속
- Nginx
  - Flutter Web 정적 파일 서빙
  - `/api/*` 요청을 FastAPI로 reverse proxy
- FastAPI
  - `/heritage/*`: 문화유산청 Open API XML 조회
  - `/ai/*`: DETA 기반 손상 탐지
  - `/image/*`: Firebase Storage 이미지 프록시

### 3.2 현재 코드 기준 실제 구조

```mermaid
flowchart LR
    U[사용자 브라우저]
    N[Nginx 컨테이너<br/>listen 80<br/>host port 3001]
    F[FastAPI 컨테이너<br/>port 8080]
    K[국가유산청 Open API<br/>khs.go.kr]
    M[DETA 모델<br/>.pth/.pt]
    FS[Firebase Storage]
    FB[Firebase Firestore / Storage<br/>프론트 직접 사용]

    U --> N
    N -->|정적 파일| U
    N -->|/api/*| F
    N -->|/image/* 직접 프록시도 가능| F

    F -->|/heritage/*| K
    F -->|/ai/*| M
    F -->|/image/*| FS

    U -->|Firebase SDK 직접 호출| FB
```

### 3.3 중요한 실무 포인트

1. 웹 기준 진입점은 Nginx다.
- `docker-compose.yml`에서 `heritage-web` 컨테이너가 호스트 `3001` 포트로 노출된다.
- 컨테이너 내부 Nginx는 80 포트로 동작한다.

2. FastAPI는 별도 8080 포트로도 직접 노출된다.
- `heritage-api` 컨테이너는 호스트 `8080:8080`으로 열려 있다.
- 운영상 Nginx 뒤에서만 쓰더라도 직접 접근은 가능하다.

3. 프론트엔드는 Firebase를 백엔드만 통해 쓰는 구조가 아니다.
- 이미지 프록시는 백엔드를 타지만,
- 조사 데이터 저장, 커스텀 문화유산, 사진 업로드 등은 Flutter가 Firebase SDK로 직접 접근하는 코드가 이미 들어 있다.

4. 요청하신 “Python 3.11 + PyTorch runtime”는 현재 Dockerfile과 다르다.
- 실제 `server/Dockerfile`은 `python:3.9-slim` 기반이다.
- 인수인계 시 런타임 버전 불일치에 주의해야 한다.

---

## 4. DIAGRAM 1 상세 설명: Overall System Architecture

### 4.1 사용자 -> Nginx

사용자는 브라우저에서 웹 앱에 접속한다.  
Nginx는 Flutter Web 빌드 결과물을 정적으로 제공한다.

관련 파일:
- `nginx.conf`
- `docker-compose.yml`
- `my_cross_app/build/web` (빌드 산출물, 런타임 마운트 대상)

### 4.2 Nginx -> FastAPI

Nginx는 기본적으로 `/api/` 경로를 FastAPI로 프록시한다.

동작 방식:
- 브라우저 요청: `/api/heritage/list`
- Nginx `location /api/`
- `proxy_pass http://heritage-api:8080/;`
- 결과적으로 FastAPI에는 `/heritage/list`로 전달된다.

추가 사항:
- `nginx.conf`에는 `/image/` 전용 location도 별도로 있다.
- 즉 이미지 프록시는 `/api/image/proxy` 경유도 가능하고, `/image/proxy` 직접 경유도 가능하다.
- 다만 현재 Flutter 웹은 `Env.proxyBase == /api`를 사용하므로 실사용 경로는 `/api/image/proxy` 쪽에 가깝다.

### 4.3 FastAPI `/heritage/*`

역할:
- 문화유산청 Open API 호출
- XML 응답 수신
- `xmltodict`로 파싱
- JSON 형태로 프론트에 반환

관련 파일:
- `server/heritage/router.py`
- `server/heritage/service.py`
- `server/heritage/utils.py`

### 4.4 FastAPI `/ai/*`

역할:
- 서버 시작 시 AI 모델 로딩 시도
- 추론 시 업로드 이미지 검증
- PIL RGB 변환
- DETA 기반 객체 탐지
- 클래스별 threshold 적용
- NMS 수행
- 손상 등급 계산 후 JSON 반환

관련 파일:
- `server/ai/router.py`
- `server/ai/service.py`
- `server/ai/loader.py`
- `server/ai/model.py`

### 4.5 FastAPI `/image/*`

역할:
- Firebase Storage 공개 URL만 허용
- 메모리 캐시 확인
- 디스크 캐시 확인
- 없으면 원본 다운로드
- 필요 시 리사이즈/압축
- 가능하면 WebP 변환
- 응답 반환

관련 파일:
- `server/image/router.py`
- `server/image/cache_manager.py`

---

## 5. DIAGRAM 2 상세 설명: 유산 조회 흐름

요청하신 파이프라인은 다음과 같은 의도를 가진다.

```mermaid
flowchart LR
    A[Flutter App 검색 요청]
    B[Nginx]
    C[FastAPI heritage/router.py]
    D[국가유산청 Open API]
    E[XML -> JSON 변환]
    F[앱 목록 UI 표시]

    A --> B
    B --> C
    C --> D
    D --> E
    E --> F
```

### 5.1 현재 실제 요청 흐름

1. Flutter 앱이 검색 요청 생성
- 예: `/heritage/list?keyword=숭례문&page=1&size=20`
- 실제 웹 기준 최종 호출 URL은 대개 `/api/heritage/list?...`

2. Nginx가 `/api/*`를 FastAPI로 프록시

3. FastAPI `heritage/router.py`가 목록 엔드포인트를 처리
- `GET /heritage/list`
- 파라미터: `keyword`, `kind`, `region`, `page`, `size`

4. `heritage/service.py`가 문화유산청 Open API 호출
- 기본 URL: `http://www.khs.go.kr/cha`
- 목록 API: `SearchKindOpenapiList.do`

5. XML 응답을 `xmltodict.parse()`로 파싱

6. 내부 필드를 프론트 친화적인 JSON으로 재조립
- `id`
- `kindCode`
- `kindName`
- `name`
- `sojaeji`
- `addr`
- `ccbaKdcd`, `ccbaAsno`, `ccbaCtcd`

7. Flutter 목록 화면이 결과를 렌더링

### 5.2 현재 코드와 요청사항의 차이

아래 두 항목은 요청하신 설계 설명에는 있지만, 현재 서버 코드에는 구현되어 있지 않다.

1. 서버 측 1시간 TTL 캐시
- 현재 `server/heritage/service.py`에는 목록/상세 캐시 로직이 없다.
- 즉 문화유산청 API 응답은 매 요청마다 새로 조회한다.

2. 목록 조회 시 주소 누락 항목에 대한 상세 API 병렬 보강
- 현재 백엔드에서는 목록 응답 후 상세 API를 병렬 호출해 주소를 메우지 않는다.
- 대신 프론트 `asset_select_screen.dart`에서 각 행 표시 시 상세 주소를 지연 조회한다.
- 이때 `_detailAddressCache`라는 화면 단위 메모리 캐시를 사용한다.

### 5.3 실제 상세 주소 보강은 어디서 하는가

현재는 프론트에서 아래 방식으로 처리한다.

1. 목록 API로 기본 데이터 수신
2. 각 행 렌더링 시 필요하면 `/heritage/detail` 추가 호출
3. `ccbaLcad` 우선, 없으면 `ccbaLcto` 사용
4. 결과를 화면 메모리 캐시에 저장

즉, "주소 보강"은 현재 백엔드 집계 파이프라인이 아니라 Flutter 화면 로직에 있다.

### 5.4 인수인계 시 개선 포인트

향후 요청하신 설계대로 맞추려면 아래 순서로 정리하는 것이 좋다.

1. `server/heritage/service.py`에 TTL 캐시 추가
2. 목록 결과 중 주소 누락 항목만 선별
3. `asyncio.gather()`로 상세 API 병렬 호출
4. 주소 보강된 결과를 서버에서 일괄 반환
5. 프론트의 행 단위 상세 조회를 축소 또는 제거

---

## 6. DIAGRAM 3 상세 설명: AI 손상 탐지 흐름

```mermaid
flowchart LR
    A[사용자 사진 선택/촬영]
    B[POST /ai/damage/infer]
    C[입력 검증]
    D[PIL RGB 변환 / 크기 조정]
    E[DETA 추론]
    F[threshold 적용]
    G[NMS IoU=0.1]
    H[등급 계산]
    I[JSON 반환]

    A --> B --> C --> D --> E --> F --> G --> H --> I
```

### 6.1 추론 엔드포인트

- `POST /ai/damage/infer`
- 업로드 필드명: `image`
- `multipart/form-data`

### 6.2 서버 시작 시 모델 로딩

FastAPI lifespan에서 `load_ai_model()`을 호출한다.

동작:
- 서버 시작 시 최대 3회 재시도
- `MODEL_PATH` 환경변수 우선 확인
- 없으면 `server/ai/` 내부의 우선순위 파일 탐색
- `.pth` 또는 `.pt` 체크포인트 로딩
- 가능한 경우 GPU 사용, 실패 시 CPU fallback

모델 탐색 우선순위 핵심:
- `MODEL_PATH`
- `hanok_damage_model.pth`
- `hanok_damage_model.pt`
- `best_model.pth`
- `best_model.pt`
- 지정 디렉터리 내 best checkpoint 탐색

### 6.3 입력 전처리

`server/ai/service.py` 기준:

1. 모델 로드 여부 확인
2. 업로드 파일 크기 확인
- 0 byte 금지
- 10MB 초과 금지
3. PIL 이미지 로드
4. RGB 변환
5. 너무 큰 경우 최대 4096 기준으로 축소
6. `DetaImageProcessor`로 텐서 변환

### 6.4 추론 및 후처리

1. base threshold 0.05로 raw detection 추출
2. 클래스별 threshold 적용
3. 클래스별 NMS 적용
4. 결과 라벨 변환
5. 손상 등급 계산

### 6.5 클래스별 threshold

현재 코드 기준:

- 갈램: `0.30`
- 균열: `0.25`
- 부후: `0.15`
- 압괴/터짐: `0.25`

주의:
- 코드 내부 한글 라벨 문자열 일부는 인코딩이 깨져 보일 수 있으나, 의도된 클래스 매핑은 위 4종이다.
- 문서/기획 표현에서 "갈램"으로 되어 있으나 일반적으로는 "갈라짐"으로 표기될 수 있으므로 운영 문서 정리 시 용어 통일이 필요하다.

### 6.6 NMS 설정

- IoU threshold: `0.1`

### 6.7 등급 계산

현재 실제 코드는 "A~D 단일 4단계"가 아니라 아래 5단계에 가깝다.

- A
- B
- C1
- C2
- D

기준은 검출 결과 중 최고 score 기반이다.

- score >= 0.85: D
- score >= 0.75: C2
- score >= 0.60: C1
- score >= 0.50: B
- 그 외: A

즉 요청하신 "A~D" 설명은 큰 방향은 맞지만, 실제 응답은 `C1`, `C2`가 포함될 수 있다.

### 6.8 응답 형식

```json
{
  "detections": [
    {
      "label": "균열",
      "label_id": 1,
      "score": 0.81,
      "bbox": [120.0, 88.5, 340.2, 201.8]
    }
  ],
  "count": 1,
  "grade": "C2",
  "explanation": "균열 손상이 명확히 관찰됩니다. 모니터링 및 보수 조치가 필요합니다."
}
```

### 6.9 장애 대응 포인트

AI 관련 실패는 주로 아래 경우다.

1. 모델 파일 없음
2. 모델 로딩 실패
3. GPU/CUDA 메모리 부족
4. 이미지가 너무 큼
5. Transformers/PyTorch 버전 이슈

특히 메모리 부족 시:
- 507 응답을 사용할 수 있음
- 클라이언트는 재시도하지 않도록 분기하고 있다

---

## 7. DIAGRAM 4 상세 설명: 이미지 프록시 & 배포 구조

### 7.1 이미지 프록시 흐름

```mermaid
flowchart LR
    A[앱 이미지 요청]
    B[/image/proxy 또는 /api/image/proxy]
    C{메모리 캐시 HIT?}
    D{디스크 캐시 HIT?}
    E[Firebase Storage 다운로드]
    F[리사이즈/압축/WebP 변환]
    G[캐시 저장]
    H[응답 반환]

    A --> B --> C
    C -->|Yes| H
    C -->|No| D
    D -->|Yes| H
    D -->|No| E --> F --> G --> H
```

### 7.2 현재 이미지 프록시 구현

입력:
- `url`: Firebase Storage 공개 URL
- `maxWidth`
- `maxHeight`
- `quality`

검증:
- `https://firebasestorage.googleapis.com/` 로 시작하는 URL만 허용

캐시 계층:

1. 메모리 캐시
- 프로세스 메모리 dict
- TTL: 4시간
- 최대 항목 수: 500

2. 디스크 캐시
- 경로: `server/image/.cache/`
- TTL: 4시간
- 최대 항목 수: 800
- 최대 총 용량: 512MB

### 7.3 캐시 응답 헤더

캐시 상태는 `X-Cache`로 구분할 수 있다.

- `HIT-MEM`
- `HIT-DISK`
- `MISS`

### 7.4 포맷 변환

현재 구현은 “항상 WebP”는 아니다.

실제 동작:
- PNG면 PNG 유지 가능
- 알파 채널 없는 일반 이미지면 WebP 저장 시도
- 실패하면 JPEG/PNG fallback

즉 요청하신 “MISS -> Firebase -> WebP 변환 -> 저장 -> 반환”은 대체로 맞지만, 실제 코드는 이미지 포맷에 따라 분기한다.

### 7.5 Flutter에서 프록시를 쓰는 방식

`ImageUrlHelper.buildOptimizedUrl()`가 Firebase Storage URL을 감지해서 아래 형식으로 바꾼다.

- 기본: `Env.proxyBase/image/proxy?url=...`
- 웹 기본 `Env.proxyBase`는 `/api`
- 즉 보통 `/api/image/proxy?...`

---

## 8. 배포 구조

### 8.1 Docker Compose 구성

현재 `docker-compose.yml` 기준 서비스는 3개다.

1. `heritage-web`
- 이미지: `nginx:alpine`
- 호스트 포트: `3001:80`
- 역할: Flutter Web 정적 파일 서빙 + FastAPI 프록시

2. `heritage-api`
- `./server` Dockerfile로 빌드
- 호스트 포트: `8080:8080`
- 역할: FastAPI API 서버

3. `firebase-cors-setup`
- 참고용 유틸리티 컨테이너
- 실제 앱 실행 핵심 경로는 아님

### 8.2 요청하신 배포 구조와 실제 차이

요청하신 설명:
- Nginx 컨테이너 포트 80
- FastAPI 8080
- Python 3.11 + PyTorch
- Model volume, image cache volume 분리

현재 실제 코드:
- Nginx 컨테이너 내부는 80이 맞지만, 호스트 노출 포트는 3001
- FastAPI 8080은 맞음
- Python 3.9-slim 사용
- 모델 파일과 이미지 캐시는 별도 Docker named volume이 아니라 `./server:/app` 바인드 마운트 안에 포함됨

즉 운영 문서나 인프라 다이어그램을 다시 그릴 때 아래처럼 적는 것이 정확하다.

```mermaid
flowchart TB
    subgraph Host
        WC[./my_cross_app/build/web]
        NG[./nginx.conf]
        SRV[./server]
    end

    subgraph Docker Compose
        W[heritage-web<br/>3001:80]
        A[heritage-api<br/>8080:8080]
    end

    WC --> W
    NG --> W
    SRV --> A
```

### 8.3 Nginx 역할 정리

`nginx.conf` 주요 기능:

1. Flutter Web 정적 파일 제공
2. `/api/*` -> FastAPI 프록시
3. `/image/*` -> FastAPI 프록시
4. 대용량 이미지 업로드 허용
- `client_max_body_size 25M`
5. CSP/CORS 헤더 추가

### 8.4 서버 런타임

FastAPI 컨테이너:
- Python 3.9-slim
- `uvicorn main:app --host 0.0.0.0 --port 8080`
- 주요 패키지:
  - fastapi
  - uvicorn
  - httpx
  - xmltodict
  - pillow
  - torch
  - torchvision
  - transformers
  - python-multipart

---

## 9. 실제 API 엔드포인트 정리

### 9.1 헬스체크 및 기본 정보

- `GET /`
- `GET /health`

### 9.2 문화유산 API

- `HEAD /heritage/list`
- `GET /heritage/list`
- `HEAD /heritage/detail`
- `GET /heritage/detail`

주요 파라미터:
- `keyword`
- `kind`
- `region`
- `page`
- `size`

### 9.3 AI API

- `GET /ai/model/status`
- `POST /ai/damage/infer`

### 9.4 이미지 프록시 API

- `GET /image/proxy`
- `GET /image/proxy/health`
- `GET /image/proxy/info`

웹 실사용 기준 예시:
- `/api/heritage/list?...`
- `/api/ai/model/status`
- `/api/ai/damage/infer`
- `/api/image/proxy?url=...`

---

## 10. 프론트엔드 관점에서의 서버 연동 방식

### 10.1 API 베이스 URL 결정

`my_cross_app/lib/core/config/env.dart` 기준:

1. `--dart-define=API_BASE=...`가 있으면 우선 사용
2. 웹이면 `Uri.base.origin + /api`
3. Android 에뮬레이터면 `http://10.0.2.2:8080`
4. 나머지는 `http://localhost:8080`

이 설정 때문에 웹 배포에서는 Nginx 프록시를 전제로 움직인다.

### 10.2 문화유산 목록 화면

핵심 파일:
- `my_cross_app/lib/features/heritage_list/data/heritage_api.dart`
- `my_cross_app/lib/features/heritage_list/presentation/asset_select_screen.dart`

역할:
- 목록 조회
- 상세 주소 지연 보강
- Firebase의 사용자 추가 문화유산 데이터 병합

### 10.3 상세 화면 / 조사 화면

핵심 파일:
- `my_cross_app/lib/features/heritage_detail/presentation/basic_info_screen.dart`

주의:
- 이 파일은 매우 큰 화면/기능 집합 파일이다.
- 향후 유지보수 난도가 높으므로 분리 리팩터링 우선순위가 높다.

### 10.4 Firebase 연동

프론트는 아래를 직접 수행한다.

- Firestore 데이터 조회/저장
- Firebase Storage 이미지 업로드
- 커스텀 문화유산 관리
- 각종 조사 데이터 저장

즉 이 프로젝트를 단순히 "Flutter + FastAPI"만으로 인계하면 부족하고, Firebase 권한/규칙/프로젝트 설정도 함께 넘겨야 한다.

---

## 11. 요청하신 다이어그램 설명과 실제 구현의 차이 요약

인수인계 시 가장 중요하므로 별도로 정리한다.

### 11.1 Heritage Lookup Flow 차이

요청 설명:
- XML -> JSON 변환 후 서버 메모리 캐시에 1시간 저장
- 주소 누락 시 상세 API를 병렬 호출해 보강

실제:
- 서버 캐시 없음
- 서버 병렬 상세 보강 없음
- 프론트가 행 단위로 상세 주소를 추가 조회
- 프론트 화면 메모리 캐시만 있음

### 11.2 AI Damage Detection Flow 차이

요청 설명:
- A~D 등급

실제:
- A, B, C1, C2, D 등급

### 11.3 Image Proxy Flow 차이

요청 설명:
- MISS 시 WebP 변환 후 캐시 저장

실제:
- 포맷에 따라 WebP/PNG/JPEG 분기
- 메모리 + 디스크 캐시 2단계
- TTL은 1시간이 아니라 4시간

### 11.4 Deployment Structure 차이

요청 설명:
- Python 3.11
- 모델 파일, 이미지 캐시를 외부 볼륨으로 분리

실제:
- Python 3.9-slim
- `./server:/app` 바인드 마운트 내부에 모델/캐시 포함

---

## 12. 운영 시 반드시 넘겨야 할 항목

### 12.1 외부 연동 정보

1. 문화유산청 Open API 접근 가능 여부
- 현재 코드는 인증키 없이 공개 XML 엔드포인트를 직접 호출한다.
- API 정책 변경 시 서버가 바로 깨질 수 있다.

2. Firebase 프로젝트 정보
- Firebase 프로젝트 ID
- Firestore 규칙
- Storage 규칙
- 웹 앱 설정값
- 서비스 계정 여부

3. AI 모델 파일
- 현재 저장소에는 실제 `.pth` 파일이 포함되어 있지 않을 수 있다.
- 반드시 운영용 체크포인트 원본 위치를 함께 인계해야 한다.

### 12.2 인프라/실행 정보

1. 웹 접속 주소
2. API 직접 접속 주소
3. Docker Compose 실행 사용자
4. 서버 리소스
- 메모리
- CPU
- GPU 유무

### 12.3 배포 산출물

1. Flutter web build 결과물 생성 절차
2. `docker-compose up --build -d` 실행 절차
3. 재배포 스크립트 사용법

---

## 13. 실행 및 점검 절차

### 13.1 로컬/서버 공통 기본 점검

1. FastAPI 헬스체크

```bash
curl http://localhost:8080/health
```

2. AI 모델 상태 확인

```bash
curl http://localhost:8080/ai/model/status
```

3. 문화유산 목록 확인

```bash
curl "http://localhost:8080/heritage/list?keyword=숭례문&page=1&size=5"
```

4. 이미지 프록시 정보 확인

```bash
curl http://localhost:8080/image/proxy/info
```

### 13.2 Docker Compose 실행

```bash
docker-compose up --build -d
docker-compose ps
docker-compose logs -f heritage-api
```

### 13.3 웹 확인

- 웹: `http://localhost:3001`
- API 문서: `http://localhost:8080/docs`

---

## 14. 장애 포인트 및 트러블슈팅

### 14.1 AI 모델이 안 뜨는 경우

점검 순서:

1. 모델 파일 존재 확인
2. `MODEL_PATH` 환경변수 확인
3. 컨테이너 로그에서 `load_ai_model()` 실패 메시지 확인
4. 메모리 부족 여부 확인
5. GPU 드라이버/CUDA 사용 여부 확인

### 14.2 문화유산 목록이 비는 경우

점검 순서:

1. `khs.go.kr` 외부 접근 가능 여부
2. 해당 XML 구조 변경 여부
3. `xmltodict` 파싱 결과 구조 변경 여부
4. 목록 파라미터 (`pageIndex/pageUnit`, `pageNo/numOfRows`) 대응이 여전히 유효한지 확인

### 14.3 이미지가 안 보이는 경우

점검 순서:

1. 원본 URL이 `firebasestorage.googleapis.com`인지 확인
2. 프록시 URL이 `/api/image/proxy?url=...` 형식인지 확인
3. Nginx 프록시 통과 여부 확인
4. Firebase Storage 권한/CORS 확인
5. `server/image/.cache` 권한 및 디스크 용량 확인

### 14.4 웹은 뜨는데 API가 실패하는 경우

점검 순서:

1. Nginx `/api/` 프록시 확인
2. `heritage-api` 컨테이너 상태 확인
3. 8080 포트 직접 호출 확인
4. 브라우저 네트워크 탭에서 실제 요청 URL 확인

---

## 15. 기술 부채 및 개선 우선순위

### 우선순위 높음

1. `heritage` 서버 캐시 도입
- 외부 API 호출량 감소
- 응답 속도 개선

2. 목록 단계 주소 보강을 서버로 이동
- 프론트의 행 단위 N+1 요청 제거

3. `basic_info_screen.dart` 분리
- 현재 유지보수 리스크가 큼

4. 배포 문서와 실제 구성 일치화
- Python 버전
- 포트
- 볼륨 구조

### 우선순위 중간

1. Docker 이미지 경량화
2. 환경변수 정리
3. 로깅 체계 구조화
4. 테스트 보강

### 우선순위 낮음

1. 문서 중복 제거
2. 한글 용어 통일
3. 인코딩 깨짐 정리

---

## 16. 후임자 체크리스트

아래 항목을 받지 못하면 정상 운영 인수인계가 끝난 것이 아니다.

- [ ] 운영 서버 접속 정보
- [ ] Docker Compose 실행 권한
- [ ] Firebase 프로젝트 접근 권한
- [ ] Firestore/Storage 규칙
- [ ] 실제 AI 모델 체크포인트 파일
- [ ] 문화유산청 API 장애 대응 방법
- [ ] 웹 재배포 절차
- [ ] API 로그 확인 절차
- [ ] 장애 발생 시 담당자/연락 체계

---

## 17. 결론

이 프로젝트는 표면적으로는 "Flutter Web + Nginx + FastAPI + AI 추론 서버" 구조지만, 실제 운영 관점에서는 아래 네 축을 동시에 관리해야 한다.

1. Nginx 기반 웹 배포
2. FastAPI 기반 문화유산/AI/이미지 프록시 API
3. Firebase 직접 연동 기능
4. 외부 AI 모델 파일 및 런타임 환경

특히 인수인계 시 가장 많이 놓치는 부분은 아래 두 가지다.

1. 문화유산 조회 설계 문서와 현재 구현이 다르다는 점
2. Firebase가 백엔드 뒤에 완전히 숨겨진 구조가 아니라 프론트에 직접 붙어 있다는 점

이 두 가지를 명확히 이해한 상태에서 유지보수를 시작해야 이후 장애 분석과 기능 확장이 수월하다.
