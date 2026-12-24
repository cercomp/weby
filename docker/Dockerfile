## First stage (base - only compiles and installs gems)
FROM ruby:3.3.14-slim-bookworm AS base

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      build-essential \
      curl \
      git \
      libffi-dev \
      libmagickwand-dev \
      libncurses-dev \
      libpng-dev \
      libpq-dev \
      libreadline-dev \
      libsqlite3-dev \
      libssl-dev \
      libxslt-dev \
      zlib1g \
      zlib1g-dev && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /opt/weby

# Install bundler first so changes to Gemfile or app code don't reinstall it
RUN gem install bundler -v '2.4.20'

# Copy only dependency manifests and local gem/engine specs so bundle install stays cached
COPY Gemfile Gemfile.lock ./
COPY vendor/gems/ ./vendor/gems/
COPY vendor/engines/calendar/calendar.gemspec ./vendor/engines/calendar/
COPY vendor/engines/calendar/lib/calendar/version.rb ./vendor/engines/calendar/lib/calendar/
COPY vendor/engines/feedback/feedback.gemspec ./vendor/engines/feedback/
COPY vendor/engines/feedback/lib/feedback/version.rb ./vendor/engines/feedback/lib/feedback/
COPY vendor/engines/journal/journal.gemspec ./vendor/engines/journal/
COPY vendor/engines/journal/lib/journal/version.rb ./vendor/engines/journal/lib/journal/
COPY vendor/engines/sticker/sticker.gemspec ./vendor/engines/sticker/
COPY vendor/engines/sticker/lib/sticker/version.rb ./vendor/engines/sticker/lib/sticker/

# Bundle install
RUN bundle config set --local without 'development test' && \
    bundle install --jobs 4 --retry 3

## Second stage (runtime)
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

WORKDIR /opt/weby

# Copy installed gems from first stage (cached unless Gemfile/vendor specs change)
COPY --from=base /usr/local/bundle/ /usr/local/bundle/

# Copy application code after gems so code edits don't invalidate bundle layers
COPY . /opt/weby

# Files to logs, tmp and SSL directory (only runtime dirs are writable by weby)
RUN mkdir -p tmp/cache tmp/pids tmp/sockets log /etc/weby/ssl && \
    touch log/error.log log/production.log && \
    ln -sf /dev/stderr log/error.log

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
