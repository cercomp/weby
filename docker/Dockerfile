## First stage (base)
FROM ruby:3.3.14-slim-bookworm AS base

RUN apt-get update && \
    apt-get install -y --no-install-recommends imagemagick libpng-dev libpq-dev libncurses-dev libffi-dev curl build-essential libssl-dev libreadline-dev zlib1g-dev zlib1g libsqlite3-dev libmagickwand-dev libxslt-dev ghostscript gsfonts fonts-dejavu-core ntpdate nodejs file git && \
    rm -rf /var/lib/apt/lists/*

COPY . /opt/weby
WORKDIR /opt/weby

# Install bundler, dependency resolver
RUN gem install bundler -v '2.4.20'
# Bundle install
RUN bundle install --jobs 4 --retry 3 --without development test

## Second stage
FROM ruby:3.3.14-slim-bookworm

MAINTAINER DevOps Team "bd-sistemas.cercomp@ufg.br"

RUN apt-get update && \
    apt-get install -y --no-install-recommends tzdata imagemagick libpng-dev libpq-dev libmagickwand-dev ghostscript gsfonts fonts-dejavu-core ntpdate nodejs file && \
    rm -rf /var/lib/apt/lists/*

# Config time zones
ENV TZ=America/Sao_Paulo
ENV MALLOC_ARENA_MAX=2
RUN ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone

ARG CI_PROJECT_ENV
ARG CI_VERSION_ENV
ARG CI_COMMIT_SHORT_SHA
ARG RAILS_ENV
ARG SECRET_KEY_BASE

ENV CI_PROJECT_ENV $CI_PROJECT_ENV
ENV CI_VERSION_ENV $CI_VERSION_ENV
ENV CI_COMMIT_SHORT_SHA $CI_COMMIT_SHORT_SHA
ENV RAILS_ENV $RAILS_ENV
ENV SECRET_KEY_BASE $SECRET_KEY_BASE

# Create dedicated non-root system user/group (UID/GID 10001)
RUN groupadd --system --gid 10001 weby && \
    useradd --system --uid 10001 --gid weby --create-home --home-dir /home/weby --shell /usr/sbin/nologin weby

COPY . /opt/weby
WORKDIR /opt/weby

# Files to logs, tmp and SSL directory (only runtime dirs are writable by weby)
RUN mkdir -p tmp/cache tmp/pids tmp/sockets log /etc/weby/ssl && \
    touch log/error.log log/production.log && \
    ln -sf /dev/stderr log/error.log

# Copy installed gems from first stage
COPY --from=base /usr/local/bundle/ /usr/local/bundle/

# Env to system
ENV PATH=/opt/weby/bin:$PATH

# Precompile Bootsnap cache into the image for faster container startup
RUN bundle exec bootsnap precompile --gemfile app/ lib/

RUN chmod +x /opt/weby/docker/entrypoint.sh && \
    chown -R weby:weby /opt/weby/tmp /opt/weby/log /etc/weby/ssl /home/weby

EXPOSE 3000

# Run as non-root: prevents runtime writes to config/initializers, app/, lib/, etc.
USER 10001:10001

CMD ["/opt/weby/docker/entrypoint.sh", "bundle", "exec", "puma", "-C", "config/puma.rb"]
