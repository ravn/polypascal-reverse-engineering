# OCR image for tools/ocr_manual.py: Tesseract with Danish + English.
# Build once: docker build -t polypascal-ocr:latest -f tools/ocr.Dockerfile .
FROM alpine:3.20
RUN apk add --no-cache tesseract-ocr tesseract-ocr-data-dan tesseract-ocr-data-eng
