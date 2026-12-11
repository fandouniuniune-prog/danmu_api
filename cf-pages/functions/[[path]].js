import worker from '../../danmu_api/worker.js';

export const onRequest = async ({ request, env, waitUntil }) => {
  return worker.fetch(request, env, {
    waitUntil: (p) => waitUntil(p),
    passThroughOnException: () => {},
  });
};
