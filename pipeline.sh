#!/bin/bash


SAMPLES=("DRR003151" "DRR003152" "DRR003157" "DRR003158")

# Ścieżki do narzędzi
TRIMMOMATIC_JAR="trimmomatic-0.35.jar"
SALMON_BIN="/home/piotr/miniconda3/envs/salmon/bin/salmon"
ADAPTERS="TruSeq3-PE.fa"
INDEX="transcripts_index"

# Tworzenie folderów na wyniki
mkdir -p fastqc_raw fastqc_trimmed salmon_outputs

echo "### START PIPELINE ###"

# --- KROK 1: POBIERANIE DANYCH ---
echo "--- Pobieranie danych (fastq-dump) ---"
for ID in "${SAMPLES[@]}"; do
    echo "Pobieranie: $ID"
    fastq-dump --split-files --gzip "$ID"
done

# --- KROK 2 & 3: QC PRZED TRIMOWANIEM ---
echo "--- Kontrola jakości (FastQC + MultiQC) - Raw ---"
fastqc *.fastq.gz -o fastqc_raw/
multiqc fastqc_raw/ -n multiqc_raw.html

# --- KROK 4: TRIMMOMATIC ---
echo "--- Trimowanie (Trimmomatic) ---"
for ID in "${SAMPLES[@]}"; do
    echo "Przetwarzanie: $ID"
    java -jar "$TRIMMOMATIC_JAR" PE -phred33 \
        "${ID}_1.fastq.gz" "${ID}_2.fastq.gz" \
        "${ID}_forward_paired.fq.gz" "${ID}_forward_unpaired.fq.gz" \
        "${ID}_reverse_paired.fq.gz" "${ID}_reverse_unpaired.fq.gz" \
        ILLUMINACLIP:"$ADAPTERS":2:30:10 SLIDINGWINDOW:4:20 MINLEN:60
done

# --- KROK 5 & 6: QC PO TRIMOWANIU ---
echo "--- Kontrola jakości (FastQC + MultiQC) - Trimmed ---"
fastqc *_paired.fq.gz -o fastqc_trimmed/
multiqc fastqc_trimmed/ -n multiqc_trimmed.html

# --- KROK 7: SALMON ---
echo "--- Kwantyfikacja (Salmon) ---"
for ID in "${SAMPLES[@]}"; do
    echo "Kwantyfikacja dla: $ID"
    $SALMON_BIN quant -i "$INDEX" -l A \
        -1 "${ID}_forward_paired.fq.gz" \
        -2 "${ID}_reverse_paired.fq.gz" \
        --validateMappings \
        -o "salmon_outputs/transcripts_${ID: -2}" 
done

echo "--- Analiza statystyczna (DESeq2) ---"
Rscript deseq_analysis.R

echo "### PIPELINE ZAKOŃCZONY POMYŚLNIE ###"