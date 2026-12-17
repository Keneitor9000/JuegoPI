FROM node:20-alpine
WORKDIR /app
COPY server/package*.json ./server/
RUN cd server && npm install --omit=dev
COPY server ./server
COPY web ./web
WORKDIR /app/server
ENV PORT=10000
EXPOSE 10000
CMD ["node", "index.js"]
