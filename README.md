# 🧪 AI Lab — 로컬 LLM 풀스택 실습

2026년 5월 기준 트렌드: **로컬 LLM + RAG + Agent + 관측(Observability) + 워크플로우**를 직접 굴려보는 환경.

---

## 📂 디렉토리 구조

```
/home/jhpark/datco-ai/
├── docker-compose.yml          # 8개 서비스 정의
├── litellm_config.yaml         # LiteLLM 라우팅
├── init-db/init.sql            # PG 초기화 (langfuse/litellm/n8n DB 분리)
├── notebooks/                  # Jupyter 실습 노트북
│   ├── step1_hello_llm.ipynb
│   ├── step2_rag_with_qdrant.ipynb
│   ├── step3_tool_calling_agent.ipynb
│   └── step4_langfuse_observability.ipynb
└── README.md                   # ← 이 파일
```

---

## ⚡ 빠른 시작 (재실습용)

```bash
cd /home/jhpark/datco-ai

# 1) 전체 스택 기동
docker compose up -d

# 2) 모델 다운로드 (이미 받은 거면 건너뜀)
docker exec ollama ollama pull gemma3:1b           # 채팅용 (815MB)
docker exec ollama ollama pull bge-m3              # 임베딩 (1.2GB, 한국어 강함)
# 선택: docker exec ollama ollama pull gemma3:4b   # 더 큰 모델 (3.3GB)

# 3) Jupyter 접속
# http://localhost:8888  (token: ai-lab)
```

### 🌐 서비스 접속
| 서비스 | URL | 용도 |
|---|---|---|
| **Open WebUI** | http://localhost:3000 | ChatGPT 스타일 UI |
| **Jupyter** | http://localhost:8888 (token: `ai-lab`) | 코드 실습 |
| **Qdrant** | http://localhost:6333/dashboard | 벡터 DB UI |
| **Langfuse** | http://localhost:3001 | LLM 관측 (v2 사용) |
| **LiteLLM** | http://localhost:4000 | OpenAI 호환 게이트웨이 |
| **n8n** | http://localhost:5678 | 노코드 워크플로우 |
| **Ollama API** | http://localhost:11434 | LLM 추론 엔드포인트 |

---

## 📋 실습 진행 상황

| | 단계 | 상태 | 핵심 학습 |
|---|---|---|---|
| ✅ | **STEP 1.** 로컬 LLM 첫 호출 | 완료 | Ollama API, 시스템 프롬프트, 스트리밍, OpenAI SDK 호환 |
| ✅ | **STEP 2.** RAG 직접 구현 | 완료 | 임베딩, 벡터 검색, 컨텍스트 주입, 환각 방지 |
| ✅ | **STEP 3.** Tool-calling Agent | 완료 | ReAct 패턴, 1-step / 멀티스텝, JSON 강제 모드 |
| 🔄 | **STEP 4.** Langfuse 관측 | 진행 중 | `@observe()` 데코레이터, 트레이스 트리, score |
| ⬜ | **STEP 5.** n8n 워크플로우 | 대기 | 노코드 RAG 챗봇 |
| ⬜ | **STEP 6.** MCP 서버 연결 | 대기 | 도구 표준 프로토콜 |

---

## 🎓 단계별 핵심 정리

### STEP 1. 로컬 LLM 첫 호출
- `POST /api/generate` 또는 `/api/chat` (Ollama 기본 API)
- `temperature` 0.0(결정적) ↔ 1.5(창의적)
- 스트리밍 응답: `"stream": true` + `iter_lines`로 청크 처리
- LiteLLM 게이트웨이로 OpenAI SDK 그대로 사용 가능

### STEP 2. RAG (Retrieval-Augmented Generation)
**5단계 파이프라인**: Chunking → Embedding → Indexing → Retrieval → Generation

```python
# bge-m3로 1024차원 벡터 생성 → Qdrant에 저장
# 질문 → 임베딩 → 코사인 유사도 검색 → 상위 K개 청크 → LLM 컨텍스트
```

**환각 방지 프롬프트 패턴**:
```
다음은 회사 내부 문서입니다. 이 정보만 사용해서 답하세요. 
모르면 "문서에 없습니다"라고 하세요.
```

### STEP 3. Tool-calling Agent (ReAct)
**역할 분담**:
- 개발자: 도구 함수 + JSON 명세 작성
- LLM: 어느 도구를 어떤 인자로 부를지 **결정** (코드 실행은 못 함)
- 코드: LLM 결정대로 진짜 함수 실행 + 결과를 다시 LLM에 전달

**1-step vs 멀티스텝**:
- 1-step: 도구 1개 호출 → 답변 (단순 질문)
- 멀티스텝 ReAct: `Thought → Action → Observation` 루프 (비교/의존 호출)

**JSON 강제 모드**: `payload["format"] = "json"` → llama.cpp 레벨에서 grammar constraint

### STEP 4. Langfuse Observability
- `@observe()` 한 줄로 함수 자동 트레이싱
- 멀티스텝은 **트리 구조**로 시각화
- 토큰/지연/비용 자동 집계
- Production LLM 디버깅의 표준 도구

---

## 🐛 트러블슈팅 기록

### 1. Jupyter가 12분간 시작 안 함
**원인**: docker-compose에서 `pip install langchain llama-index sentence-transformers ...` 무거운 패키지 한꺼번에 설치  
**해결**: `--no-deps`로 핵심 3개(`qdrant-client openai requests`)만 설치, 나머지는 노트북 안에서 `%pip install`

### 2. RAG 검색이 완전히 빗나감 (nomic-embed-text)
**증상**: "휴가 며칠?" 질문에 sLLM, 회사 위치 청크가 1~3위로 잡힘. 점수도 0.82~0.85로 다 비슷  
**원인**: `nomic-embed-text`는 영어 위주, 한국어 분별력 약함  
**해결**: `bge-m3` (다국어 임베딩, 1024차원)로 교체 → 정답이 1위로, 점수 격차도 명확  
**교훈**: **RAG 품질의 80%는 임베딩 모델 선택**. 다국어/한국어는 bge-m3가 default

### 3. Ollama가 모델 로딩 중 죽음 ("llama runner process has terminated")
**원인**: WSL2 메모리 15GB 중 11GB 사용 중, gemma3:4b 로딩에 4GB 필요한데 free 2.6GB뿐  
**해결**:
1. 안 쓰는 컨테이너 stop (open-webui, litellm, n8n, langfuse) → 1.9GB 확보
2. 모델 다운그레이드: gemma3:4b (3.3GB) → gemma3:1b (815MB)

### 4. KeyError: 'response' on Ollama API
**증상**: `r.json()["response"]`에서 KeyError  
**원인**: 모델 미다운로드 또는 OOM으로 Ollama가 에러 JSON 반환  
**해결**: `data = r.json(); if "response" not in data: return error_msg` 가드 추가

### 5. ReAct에서 LLM이 잘못된 JSON 형식 답변
**증상 예시**:
```python
{"action": "calculator"}     # ← "tool"이어야 함
{"100+50": "반"}             # ← 인자 키/값 이상
```
**원인**: 1B 모델의 instruction following 한계  
**해결 시도**:
- `format: "json"`으로 grammar 강제 → JSON 구조는 보장됨
- 키 이름으로 분기 (`{"tool": ...}` vs `{"final": ...}`) → action 필드 헷갈림 제거
**교훈**: 작은 모델은 **structured output + multi-step reasoning** 한계 명확. Production은 7B+ 또는 Claude/GPT 권장.

### 6. Langfuse v3 ClickHouse 의존성 에러
**증상**: `Error: CLICKHOUSE_URL is not configured`  
**원인**: Langfuse v3는 ClickHouse + Redis + Minio 필요  
**해결**: `image: langfuse/langfuse:2`로 다운그레이드. PostgreSQL만으로 동작

### 7. Qdrant 신버전 API 변경
- `recreate_collection` → deprecated, `delete_collection + create_collection` 사용
- `.search()` → `.query_points()` 로 변경, `.points` 속성으로 결과 접근

---

## 💡 핵심 깨달음 (Lessons Learned)

1. **Ollama vs LiteLLM**: Ollama는 추론 엔진(실제 모델 실행), LiteLLM은 라우터(OpenAI API 호환 변환). 둘은 다른 레이어.

2. **임베딩 모델 선택이 RAG 품질의 80%**: 한국어/다국어는 bge-m3, 영어 전용이면 nomic-embed-text나 OpenAI embedding.

3. **JSON 강제(grammar constraint)는 production 필수**: 작은 모델일수록 structured output 안정화에 효과적.

4. **환각은 멀티스텝에서 더 위험**: STEP 3에서 LLM이 부산 날씨를 안 부르고 "4도 더 따뜻"이라 답한 케이스 — 우연히 맞았을 뿐. 도구 호출 강제 프롬프트로 방어.

5. **모델 크기는 직선적이지 않다**: 1b → 4b가 4배지만 능력은 4배 이상 차이. 멀티스텝 ReAct는 7B+가 필요.

6. **노트북 == PoC, 실서비스는 별도 API**: `react_agent()` 함수 그대로 FastAPI 엔드포인트에 넣으면 production 가능. 비즈니스 로직은 동일.

---

## 🔧 메모리 부족 시 대처

```bash
# 안 쓰는 컨테이너 끄기 (~2GB 확보)
docker stop open-webui litellm n8n langfuse

# 다시 켤 때
docker start langfuse n8n      # STEP 4, 5 진행 시
```

작은 모델로 다운그레이드:
- `LLM = "gemma3:1b"` (815MB) ← 현재 사용 중
- `LLM = "gemma3:4b"` (3.3GB) ← 메모리 충분할 때
- `LLM = "qwen2.5:3b"` (~2GB) ← 한국어 + tool-calling 강함

---

## 📚 다운로드된 모델 (Ollama)

```bash
docker exec ollama ollama list
```

| 모델 | 크기 | 용도 |
|---|---|---|
| `gemma3:1b` | 815 MB | 채팅 (현재 default) |
| `gemma3:4b` | 3.3 GB | 채팅 (더 좋은 품질) |
| `bge-m3` | 1.2 GB | 임베딩 (한국어, 1024차원) |
| `nomic-embed-text` | 274 MB | 임베딩 (영어 위주, 768차원) |

---

## 🎯 다음에 할 일

- [ ] STEP 4 완료: Langfuse 키 발급 → 노트북 실행 → 트레이스 시각화 확인
- [ ] STEP 5: n8n으로 노코드 RAG 챗봇 (Webhook → Ollama → Slack 워크플로우)
- [ ] STEP 6: MCP 서버 만들기 (Tool 표준 프로토콜)
- [ ] (도전) `react_agent`에 RAG 검색을 도구로 통합 — STEP 2 + 3 결합

---

## 🛑 정리/종료

```bash
# 일시 정지 (데이터 유지)
docker compose stop

# 완전 제거 (데이터 유지, 컨테이너만 삭제)
docker compose down

# 데이터까지 다 삭제
docker compose down -v
```
