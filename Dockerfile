# ────────────────────────────────────────────────────────────
# Docker image: annotated-variant-calling pipeline
# Tools: bcftools 1.23.1, htslib 1.23.1, bwa, samtools, fastp, snakemake
# ────────────────────────────────────────────────────────────
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

# ── 1. System-level dependencies ────────────────────────────
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        bzip2 \
        zlib1g-dev \
        libncurses-dev \
        libbz2-dev \
        liblzma-dev \
        libcurl4-openssl-dev \
        libssl-dev \
        ca-certificates \
        python3 \
        python3-pip \
        wget \
        curl \
        git \
    && rm -rf /var/lib/apt/lists/*

# ── 2. Install each tool from source ────────────────────────
WORKDIR /opt

# --- htslib (required by samtools & bcftools) ---------------
ENV HTSLIB_VERSION=1.23.1
RUN curl -fSL -o htslib-${HTSLIB_VERSION}.tar.bz2 https://github.com/samtools/htslib/releases/download/${HTSLIB_VERSION}/htslib-${HTSLIB_VERSION}.tar.bz2 \
    && tar xf htslib-${HTSLIB_VERSION}.tar.bz2 \
    && rm htslib-${HTSLIB_VERSION}.tar.bz2 \
    && cd htslib-${HTSLIB_VERSION} \
    && ./configure --prefix=/opt/htslib-${HTSLIB_VERSION} \
    && make -j$(nproc) \
    && make install

ENV PATH=/opt/htslib-${HTSLIB_VERSION}/bin:$PATH \
    LD_LIBRARY_PATH=/opt/htslib-${HTSLIB_VERSION}/lib:$LD_LIBRARY_PATH

# --- samtools -----------------------------------------------
ENV SAMTOOLS_VERSION=1.23.1
RUN curl -fSL -o samtools-${SAMTOOLS_VERSION}.tar.bz2 https://github.com/samtools/samtools/releases/download/${SAMTOOLS_VERSION}/samtools-${SAMTOOLS_VERSION}.tar.bz2 \
    && tar xf samtools-${SAMTOOLS_VERSION}.tar.bz2 \
    && rm samtools-${SAMTOOLS_VERSION}.tar.bz2 \
    && cd samtools-${SAMTOOLS_VERSION} \
    && ./configure --prefix=/opt/samtools-${SAMTOOLS_VERSION} \
                   --with-htslib=/opt/htslib-${HTSLIB_VERSION} \
    && make -j$(nproc) \
    && make install

ENV PATH=/opt/samtools-${SAMTOOLS_VERSION}/bin:$PATH

# --- bcftools -----------------------------------------------
ENV BCFTOOLS_VERSION=1.23.1
RUN curl -fSL -o bcftools-${BCFTOOLS_VERSION}.tar.bz2 https://github.com/samtools/bcftools/releases/download/${BCFTOOLS_VERSION}/bcftools-${BCFTOOLS_VERSION}.tar.bz2 \
    && tar xf bcftools-${BCFTOOLS_VERSION}.tar.bz2 \
    && rm bcftools-${BCFTOOLS_VERSION}.tar.bz2 \
    && cd bcftools-${BCFTOOLS_VERSION} \
    && ./configure --prefix=/opt/bcftools-${BCFTOOLS_VERSION} \
                   --with-htslib=/opt/htslib-${HTSLIB_VERSION} \
    && make -j$(nproc) \
    && make install

ENV PATH=/opt/bcftools-${BCFTOOLS_VERSION}/bin:$PATH

# --- BWA ----------------------------------------------------
ENV BWA_VERSION=0.7.18
RUN git clone https://github.com/lh3/bwa.git bwa-${BWA_VERSION} \
    && cd bwa-${BWA_VERSION} \
    && git checkout v${BWA_VERSION} \
    && make -j$(nproc)

ENV PATH=/opt/bwa-${BWA_VERSION}:$PATH

# --- fastp (pre-built binary) --------------------------------
RUN curl -fSL -o /usr/local/bin/fastp http://opengene.org/fastp/fastp \
    && chmod +x /usr/local/bin/fastp

# --- snakemake -----------------------------------------------
RUN pip3 install snakemake==7.32.4

# ── 3. Helper script: gff_fix.py ────────────────────────────
RUN mkdir -p /opt/helpers
COPY gff_fix.py /opt/helpers/gff_fix.py

# ── 4. Working directory ─────────────────────────────────────
WORKDIR /data

# ── 5. Entrypoint: allow running snakemake directly ─────────
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh
ENTRYPOINT ["entrypoint.sh"]