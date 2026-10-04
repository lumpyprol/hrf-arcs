FROM eclipse-temurin:17-jdk-jammy

RUN curl -sfL "https://raw.githubusercontent.com/sbt/sbt/develop/sbt" -o /usr/local/bin/sbt \
    && chmod +x /usr/local/bin/sbt

RUN curl -sfL "https://deb.nodesource.com/setup_20.x" | bash - \
    && apt-get install -y nodejs

WORKDIR /app

# Turn-wait watcher: since we can't hook the client anymore (see below), it
# observes games the same way a human would, via a headless browser. Installed
# from just package.json first so editing watch.js doesn't bust this layer.
COPY good-game/watcher/package.json ./good-game/watcher/package.json
RUN cd good-game/watcher && npm install && npx playwright install --with-deps chromium

COPY scala-js-dom-reduced ./scala-js-dom-reduced
COPY haunt-roll-fail ./haunt-roll-fail
COPY good-game ./good-game

RUN cd good-game && sbt compile

# The haunt-roll-fail Scala source we have only goes up to 0.8.140; the
# client bundle actually served is vendored from hrf.im's 0.8.160 build
# (see haunt-roll-fail/vendor/) since we don't have source for it.
#
# Each game is pinned to the client version it was created with (the journal
# records "version X"); the client reloads itself with ?version=X and
# index.html then loads hrf-fastopt-X.js. So every version that still has
# live games must stay here under its versioned name, or those games load an
# empty board. Unversioned hrf-fastopt.js is the default for new games.
RUN mkdir -p /app/haunt-roll-fail/target/scala-2.13 \
    && cp /app/haunt-roll-fail/vendor/hrf-fastopt-0.8.160.js /app/haunt-roll-fail/target/scala-2.13/hrf-fastopt.js \
    && cp /app/haunt-roll-fail/vendor/hrf-fastopt-0.8.160.js /app/haunt-roll-fail/target/scala-2.13/hrf-fastopt-0.8.160.js \
    && cp /app/haunt-roll-fail/vendor/hrf-fastopt-0.8.157.js /app/haunt-roll-fail/target/scala-2.13/hrf-fastopt-0.8.157.js

ENV ARCS_URL=http://localhost:7070
ENV ARCS_CDN=http://localhost:7070/hrf/
ENV ARCS_PORT=7070

EXPOSE 7070

COPY entrypoint.sh /app/entrypoint.sh
RUN chmod +x /app/entrypoint.sh

ENTRYPOINT ["/app/entrypoint.sh"]
