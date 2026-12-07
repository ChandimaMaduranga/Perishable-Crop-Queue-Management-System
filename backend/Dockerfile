FROM node:22-alpine

WORKDIR /app

COPY package*.json ./

RUN npm ci --omit=dev

# Patch OS packages and remove unnecessary runtime tools
RUN apk upgrade --no-cache && \
    rm -rf /usr/local/lib/node_modules/npm \
           /usr/local/lib/node_modules/corepack \
           /opt/yarn-v* && \
    rm -f /usr/local/bin/npm /usr/local/bin/npx \
          /usr/local/bin/corepack \
          /usr/local/bin/yarn /usr/local/bin/yarnpkg

COPY . .

EXPOSE 5000

CMD ["node", "server.js"]

