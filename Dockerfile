FROM docker.io/library/ruby:4.0.10-slim-trixie AS builder
WORKDIR /root
COPY Gemfile /root/
COPY Gemfile.lock /root/
# hadolint ignore=DL3008
RUN apt-get update \
  && apt-get -y --no-install-recommends install build-essential \
  && rm -rf /var/lib/apt/lists/* \
  && bundle install \
  && rm -rf /root/.bundle/cache \
  && rm -rf /usr/local/bundle/cache/*.gem \
  && find /usr/local/bundle/gems/ -regex ".*\.[cho]" -delete

FROM docker.io/library/ruby:4.0.10-slim-trixie
# Upgrade Debian packages so security fixes land before the base image is rebuilt with them
# Only this stage upgrades: native extensions built in the builder link dynamically to these libraries, and Debian stable keeps their ABI compatible with newer versions
RUN apt-get update \
  && apt-get -y upgrade \
  && rm -rf /var/lib/apt/lists/*
# TODO: Remove json cleanup once base image includes json >= 2.19.9 (CVE-2026-33210, CVE-2026-54696)
RUN rm -f /usr/local/lib/ruby/gems/*/specifications/default/json-*.gemspec \
  && ruby_lib=$(ruby -e 'puts RbConfig::CONFIG["rubylibdir"]') \
  && ruby_arch=$(ruby -e 'puts RbConfig::CONFIG["rubyarchdir"]') \
  && rm -r "$ruby_lib/json.rb" "$ruby_lib/json" "$ruby_arch/json"
COPY --from=builder /usr/local/bundle /usr/local/bundle
WORKDIR /work
VOLUME /work
# nobody:nogroup
USER 65534:65534
ENV HOME=/tmp
ARG SOURCE_COMMIT
# Only CI passes BUILD_DATE; local builds leave it empty so an unchanged build keeps its image ID
ARG BUILD_DATE
LABEL org.opencontainers.image.revision=$SOURCE_COMMIT \
  org.opencontainers.image.created=$BUILD_DATE
ENTRYPOINT ["rubocop"]
