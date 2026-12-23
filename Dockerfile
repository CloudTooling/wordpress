# Copyright Broadcom, Inc. All Rights Reserved.
# SPDX-License-Identifier: APACHE-2.0

FROM docker.io/bitnami/minideb:bookworm

# renovate: datasource=github-tags depName=WordPress/WordPress versioning=semver-coerced
ARG WORDPRESS_VERSION="7.2"
# renovate: datasource=docker depName=bitnami/php-fpm extractVersion=^(?<version>[0-9]+\.[0-9]+\.[0-9]+)
ARG PHP_VERSION="8.4.27"
ARG DOWNLOADS_URL="downloads.bitnami.com/files/stacksmith"
ARG TARGETARCH
ARG BUILD_DATE

LABEL org.opencontainers.image.authors='Martin Reinhardt (martin@m13t.de)' \
    org.opencontainers.image.created=$BUILD_DATE \
    org.opencontainers.image.version=$WORDPRESS_VERSION \
    org.opencontainers.image.url='https://hub.docker.com/r/cloudtooling/wordpress' \
    org.opencontainers.image.documentation='https://github.com/CloudTooling/wordpress' \
    org.opencontainers.image.source='https://github.com/CloudTooling/wordpress.git' \
    org.opencontainers.image.licenses='APACHE-2.0'

ENV HOME="/" \
    OS_ARCH="${TARGETARCH:-amd64}" \
    OS_FLAVOUR="debian-12" \
    OS_NAME="linux"

COPY prebuildfs /
SHELL ["/bin/bash", "-o", "errexit", "-o", "nounset", "-o", "pipefail", "-c"]
# Install required system packages and dependencies
RUN install_packages acl ca-certificates curl less libaudit1 libbrotli1 libbsd0 libbz2-1.0 libcap-ng0 libcom-err2 libcrypt1 libcurl4 libexpat1 libffi8 libfftw3-double3 libfontconfig1 libfreetype6 libgcc-s1 libgcrypt20 libglib2.0-0 libgmp10 libgnutls30 libgomp1 libgpg-error0 libgssapi-krb5-2 libhashkit2 libhogweed6 libicu72 libidn2-0 libjpeg62-turbo libk5crypto3 libkeyutils1 libkrb5-3 libkrb5support0 liblcms2-2 libldap-2.5-0 liblqr-1-0 libltdl7 liblzma5 libmagickcore-6.q16-6 libmagickwand-6.q16-6 libmd0 libmemcached11 libncurses6 libnettle8 libnghttp2-14 libonig5 libp11-kit0 libpam0g libpcre2-8-0 libpng16-16 libpsl5 libreadline8 librtmp1 libsasl2-2 libsodium23 libsqlite3-0 libssh2-1 libssl3 libstdc++6 libsybdb5 libtasn1-6 libtidy5deb1 libtinfo6 libunistring2 libuuid1 libwebp7 libx11-6 libxau6 libxcb1 libxdmcp6 libxext6 libxml2 libxslt1.1 libzip4 libzstd1 openssl procps zlib1g
RUN --mount=type=secret,id=downloads_url,env=SECRET_DOWNLOADS_URL \
    DOWNLOADS_URL=${SECRET_DOWNLOADS_URL:-${DOWNLOADS_URL}} ; \
    mkdir -p /tmp/bitnami/pkg/cache/ ; cd /tmp/bitnami/pkg/cache/ || exit 1 ; \
    COMPONENTS=( \
      "render-template-1.0.9-167-linux-${OS_ARCH}-debian-12" \
      "php-${PHP_VERSION}-1-linux-${OS_ARCH}-debian-12" \
      "apache-2.4.68-1-linux-${OS_ARCH}-debian-12" \
      "mysql-client-12.3.2-1-linux-${OS_ARCH}-debian-12" \
      "postgresql-lib-18.4.0-0-linux-${OS_ARCH}-debian-12" \
      "libphp-${PHP_VERSION}-0-linux-${OS_ARCH}-debian-12" \
      # NOTE: "wordpress-${WORDPRESS_VERSION}-0-linux-${OS_ARCH}-debian-12" intentionally omitted \
      # here, see the TEMPORARY OVERRIDE block below. \
    ) ; \
    for COMPONENT in "${COMPONENTS[@]}"; do \
      if [ ! -f "${COMPONENT}.tar.gz" ]; then \
        curl -SsLf "https://${DOWNLOADS_URL}/${COMPONENT}.tar.gz" -O ; \
      fi ; \
      curl -SsLf "https://${DOWNLOADS_URL}/${COMPONENT}.tar.gz.sha256" -O ; \
      sha256sum -c "${COMPONENT}.tar.gz.sha256" ; \
      tar -zxf "${COMPONENT}.tar.gz" -C /opt/bitnami --strip-components=2 --no-same-owner ; \
      rm -rf "${COMPONENT}.tar.gz" "${COMPONENT}.tar.gz.sha256" ; \
    done ;
# TEMPORARY OVERRIDE: Bitnami has not published a "wordpress-${WORDPRESS_VERSION}" stacksmith
# package yet (only up to 7.0.4 as of 2026-09-18), so fetch the WordPress core payload directly
# from the official wordpress.org release instead. Unlike Moodle, WordPress core needs no
# composer/vendor step - the release tarball's top-level "wordpress/" directory already matches
# WORDPRESS_BASE_DIR, so it extracts straight into place. The Bitnami package also bundles
# wp-cli alongside WordPress core (confirmed by inspecting the still-published 7.0.4 package:
# files/wp-cli/bin/wp-cli.phar, version 2.12.0) - wordpress.org's tarball doesn't include it, so
# fetch the same wp-cli version separately from its own GitHub release to match. Once Bitnami
# publishes a real "wordpress-${WORDPRESS_VERSION}-0-..." package, delete this RUN step and
# restore the COMPONENTS entry commented out above.
RUN WORDPRESS_BUILD_CURL_OPTS=(--fail --silent --show-error --location --retry 5 --retry-all-errors --retry-delay 5 -A "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36") ; \
    curl "${WORDPRESS_BUILD_CURL_OPTS[@]}" "https://wordpress.org/wordpress-${WORDPRESS_VERSION}.tar.gz" -o /tmp/wordpress.tar.gz ; \
    tar -zxf /tmp/wordpress.tar.gz -C /opt/bitnami ; \
    rm -f /tmp/wordpress.tar.gz ; \
    mkdir -p /opt/bitnami/wp-cli/bin ; \
    curl "${WORDPRESS_BUILD_CURL_OPTS[@]}" "https://github.com/wp-cli/wp-cli/releases/download/v2.12.0/wp-cli-2.12.0.phar" -o /opt/bitnami/wp-cli/bin/wp-cli.phar ;
RUN apt-get update && apt-get upgrade -y && \
    apt-get clean && rm -rf /var/lib/apt/lists /var/cache/apt/archives
RUN chmod g+rwX /opt/bitnami
RUN find / -perm /6000 -type f -exec chmod a-s {} \; || true
RUN uninstall_packages curl

COPY rootfs /
RUN /opt/bitnami/scripts/mysql-client/postunpack.sh
RUN /opt/bitnami/scripts/apache/postunpack.sh
RUN /opt/bitnami/scripts/php/postunpack.sh
RUN /opt/bitnami/scripts/apache-modphp/postunpack.sh
RUN /opt/bitnami/scripts/wordpress/postunpack.sh
ENV APACHE_HTTPS_PORT_NUMBER="" \
    APACHE_HTTP_PORT_NUMBER="" \
    APP_VERSION="${WORDPRESS_VERSION}" \
    BITNAMI_APP_NAME="wordpress" \
    IMAGE_REVISION="1" \
    LD_LIBRARY_PATH="/opt/bitnami/postgresql/lib" \
    PATH="/opt/bitnami/wp-cli/bin:/opt/bitnami/common/bin:/opt/bitnami/php/bin:/opt/bitnami/php/sbin:/opt/bitnami/apache/bin:/opt/bitnami/mysql/bin:$PATH"

EXPOSE 8080 8443

USER 1001
ENTRYPOINT [ "/opt/bitnami/scripts/wordpress/entrypoint.sh" ]
CMD [ "/opt/bitnami/scripts/apache/run.sh" ]
