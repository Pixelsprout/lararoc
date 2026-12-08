// A constant 400 requests per second for 100 seconds, with the request mix of the feed and one chirp.
// scripts/pause.sh pauses MySQL during the run.
import http from 'k6/http';

export const options = {
	scenarios: {
		pause: {
			executor: 'constant-arrival-rate',
			rate: 400,
			timeUnit: '1s',
			duration: '100s',
			preAllocatedVUs: 200,
			maxVUs: 1500,
		},
	},
};

const params = { headers: { Accept: 'application/json', 'Accept-Encoding': 'gzip' }, timeout: '5s' };

export default function () {
	if (Math.random() < 0.8) {
		http.get(`${__ENV.BASE_URL}/api/v1/chirps`, params);
	} else {
		http.get(`${__ENV.BASE_URL}/api/v1/chirps/${1 + Math.floor(Math.random() * 200)}`, params);
	}
}
