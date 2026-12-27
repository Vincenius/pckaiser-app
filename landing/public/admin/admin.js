// Text from players only ever goes through textContent.
const $ = (id) => document.getElementById(id);
const REASONS = {
	insult: 'Beleidigung',
	hate: 'Hass oder Diskriminierung',
	sexual: 'Sexuelle Inhalte',
	threat: 'Bedrohung',
	spam: 'Spam oder Werbung',
	name: 'Anstößiger Name',
	other: 'Etwas anderes',
};
const ACTIONS = {
	close: 'Als erledigt markieren',
	reopen: 'Wieder öffnen',
	mute_1d: '1 Tag sperren',
	mute_7d: '7 Tage sperren',
	mute_forever: 'Dauerhaft sperren',
	unmute: 'Sperre aufheben',
	reset_name: 'Namen zurücksetzen',
	delete_message: 'Nachricht löschen',
};
const LOGGED = {
	close: 'Als erledigt markiert',
	reopen: 'Wieder geöffnet',
	mute_1d: '1 Tag gesperrt',
	mute_7d: '7 Tage gesperrt',
	mute_forever: 'Dauerhaft gesperrt',
	unmute: 'Sperre aufgehoben',
	reset_name: 'Name zurückgesetzt',
	delete_message: 'Nachricht gelöscht',
};
const CONFIRM = new Set(['mute_forever', 'reset_name', 'delete_message']);
let reports = [];
let showClosed = false;

const date = (iso) => new Date(iso).toLocaleString('de-DE', { dateStyle: 'medium', timeStyle: 'short' });

function el(tag, text, className) {
	const node = document.createElement(tag);
	if (text != null) node.textContent = text;
	if (className) node.className = className;
	return node;
}

async function call(path, body) {
	let response;
	try {
		response = await fetch(`/admin/api/${path}`, {
			method: body ? 'POST' : 'GET',
			headers: { 'x-pckaiser-admin': '1', 'content-type': 'application/json' },
			body: body && JSON.stringify(body),
			credentials: 'same-origin',
			cache: 'no-store',
		});
	} catch {
		return { status: 0, data: {} };
	}
	return { status: response.status, data: await response.json().catch(() => ({})) };
}

function showLogin() {
	reports = [];
	$('reports').replaceChildren();
	$('login').hidden = false;
	$('board').hidden = $('logout').hidden = true;
}

function problem(status) {
	if (status === 401) {
		showLogin();
		return 'Bitte melde dich an.';
	}
	return status === 404 || status === 0 || status >= 502
		? 'Der Server ist nicht erreichbar oder der Admin-Bereich ist ausgeschaltet.'
		: 'Das hat nicht geklappt. Bitte versuche es noch einmal.';
}

function take({ status, data }) {
	$('status').textContent = status === 200 ? '' : problem(status);
	if (status !== 200) return;
	reports = data.reports;
	$('login').hidden = true;
	$('board').hidden = $('logout').hidden = false;
	render();
}

function actionButton(report, action, messageId) {
	const button = el('button', ACTIONS[action]);
	button.type = 'button';
	button.addEventListener('click', async () => {
		if (CONFIRM.has(action) && !confirm(`${ACTIONS[action]}?`)) return;
		button.disabled = true;
		take(await call(`reports/${report.id}/action`, { action, message_id: messageId }));
		button.disabled = false;
	});
	return button;
}

function card(report) {
	const box = el('article');
	box.append(el('h2', `${report.target}: ${REASONS[report.reason] ?? report.reason}`));
	const parts = [
		`Gemeldet von ${report.reporter}`,
		date(report.created_at),
		`Partie ${report.match}`,
		report.target_reports === 1 ? '1 Meldung gegen diesen Spieler' : `${report.target_reports} Meldungen gegen diesen Spieler`,
	];
	if (report.target_now !== report.target) parts.push(`heißt jetzt ${report.target_now}`);
	box.append(el('p', parts.join(' · '), 'meta'));
	if (report.muted_until) {
		const forever = report.muted_until.startsWith('9999');
		box.append(el('p', forever ? 'Dauerhaft gesperrt' : `Gesperrt bis ${date(report.muted_until)}`, 'meta muted'));
	}
	if (report.comment) box.append(el('blockquote', report.comment));

	const deleted = new Set(report.log.filter((e) => e.action === 'delete_message').map((e) => e.message_id));
	const chat = el('ul', null, 'chat');
	for (const message of report.messages) {
		const item = el('li', null, message.id === report.message_id ? 'reported' : '');
		const line = el('div', null, 'line');
		// `by` since the group chat: a group message can come from a third player.
		line.append(el('strong', message.by ?? (message.by_target ? report.target : report.reporter)), el('time', date(message.at)));
		if (message.to_all) line.append(el('span', 'an alle', 'meta'));
		if (deleted.has(message.id)) line.append(el('span', 'gelöscht', 'muted'));
		else if (message.by_target) line.append(actionButton(report, 'delete_message', message.id));
		item.append(line, el('div', message.text));
		if (message.reactions?.length) item.append(el('div', message.reactions.map((r) => `${r.emoji} ${r.by}`).join(' · '), 'meta'));
		chat.append(item);
	}
	box.append(report.messages.length ? chat : el('p', 'Keine Nachrichten zwischen den beiden.', 'meta'));

	const actions = el('div', null, 'actions');
	const names = [report.closed ? 'reopen' : 'close', 'mute_1d', 'mute_7d', 'mute_forever'];
	if (report.muted_until) names.push('unmute');
	names.push('reset_name');
	actions.append(...names.map((name) => actionButton(report, name)));
	box.append(actions);

	if (report.log.length) {
		const log = el('ul', null, 'log');
		for (const entry of report.log) log.append(el('li', `${date(entry.at)}: ${LOGGED[entry.action] ?? entry.action}`));
		box.append(log);
	}
	return box;
}

function render() {
	const shown = reports.filter((r) => r.closed === showClosed);
	for (const button of document.querySelectorAll('[data-closed]')) {
		const closed = button.dataset.closed === 'true';
		button.setAttribute('aria-pressed', closed === showClosed);
		button.textContent = `${closed ? 'Erledigt' : 'Offen'} (${reports.filter((r) => r.closed === closed).length})`;
	}
	$('reports').replaceChildren(
		...(shown.length ? shown.map(card) : [el('p', showClosed ? 'Noch nichts erledigt.' : 'Keine offenen Meldungen.', 'meta')]),
	);
}

$('login').addEventListener('submit', async (event) => {
	event.preventDefault();
	const form = event.target;
	const button = form.querySelector('button');
	button.disabled = true;
	const { status } = await call('login', { password: form.password.value, code: form.code.value });
	button.disabled = false;
	form.code.value = '';
	if (status === 200) {
		form.reset();
		take(await call('reports'));
	} else {
		$('status').textContent =
			status === 429 ? 'Zu viele Versuche. Bitte warte 15 Minuten.'
			: status === 401 ? 'Passwort oder Code ist falsch. Jeder Code gilt nur einmal.'
			: problem(status);
	}
});
$('logout').addEventListener('click', async () => {
	const { status } = await call('logout', {});
	if (status === 200 || status === 401) {
		showLogin();
		$('status').textContent = '';
	} else {
		$('status').textContent = problem(status);
	}
});
$('reload').addEventListener('click', async () => take(await call('reports')));
for (const button of document.querySelectorAll('[data-closed]')) {
	button.addEventListener('click', () => {
		showClosed = button.dataset.closed === 'true';
		render();
	});
}

const first = await call('reports');
if (first.status === 401) showLogin();
else {
	if (first.status !== 200) showLogin();
	take(first);
}
