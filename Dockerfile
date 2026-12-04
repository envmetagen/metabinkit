FROM fedora:42

LABEL maintainer="nuno.fonseca at gmail.com" \
      version="0.2.3" \
      description="metabinkit: taxonomic binning of metagenomic/metabarcoding alignments"

RUN dnf update -y && \
    dnf install -y \
        R \
        R-core-devel \
        gcc \
        gcc-c++ \
        make \
        bzip2 \
        bzip2-devel \
        zlib-devel \
        libicu-devel \
        curl \
        tar \
        gzip \
        which \
        findutils \
        diffutils \
        gawk && \
    dnf clean all

WORKDIR /src/metabinkit
COPY exe ./exe/
COPY R ./R/
COPY install.sh .

RUN chmod a+x install.sh && \
    ./install.sh -i /opt && \
    rm -rf /src/metabinkit

ENV PATH="/opt/bin:/opt/exe:${PATH}" \
    LD_LIBRARY_PATH="/opt/lib" \
    R_LIBS_USER="/opt/Rlibs" \
    BLASTDB="/opt/db"

WORKDIR /work
CMD ["bash"]
