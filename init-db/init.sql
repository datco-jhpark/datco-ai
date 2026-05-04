-- 각 서비스용 DB 분리
CREATE DATABASE langfuse;
CREATE DATABASE litellm;
CREATE DATABASE n8n;

-- 메인 DB(ai_lab)에 pgvector 활성화 (직접 RAG 실습용)
\c ai_lab
CREATE EXTENSION IF NOT EXISTS vector;
