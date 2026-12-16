# For hosts other than Render (Fly.io, Railway, a VPS…). Mount a volume at /var/data.
FROM node:22-alpine
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev
COPY src ./src
COPY public ./public
COPY scripts ./scripts
ENV NODE_ENV=production DATA_DIR=/var/data PORT=8080
EXPOSE 8080
USER node
CMD ["node", "src/index.js"]
