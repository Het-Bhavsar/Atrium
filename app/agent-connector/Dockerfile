# Copyright (c) 2026 Het Bhavsar
# SPDX-License-Identifier: Apache-2.0
FROM node:24-alpine
WORKDIR /app
COPY package.json ./
COPY src ./src
RUN mkdir /data && chown node:node /data
USER node
ENV HOST=0.0.0.0 PORT=8790 DATA_DIR=/data
VOLUME /data
EXPOSE 8790
HEALTHCHECK --interval=30s --timeout=3s CMD wget -qO- http://127.0.0.1:8790/health || exit 1
CMD ["node", "src/serve.js"]
