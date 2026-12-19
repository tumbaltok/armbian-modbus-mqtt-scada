(() => {
  const MAX_POINTS = 60;
  const history = [];

  const el = {
    wsDot: document.getElementById('ws-dot'),
    wsStatus: document.getElementById('ws-status'),
    mqttStatus: document.getElementById('mqtt-status'),
    dbStatus: document.getElementById('db-status'),
    sensorStatus: document.getElementById('sensor-status'),
    gaugeArc: document.getElementById('gauge-arc'),
    valMa: document.getElementById('val-ma'),
    valMa2: document.getElementById('val-ma2'),
    valRaw: document.getElementById('val-raw'),
    valEng: document.getElementById('val-eng'),
    valUnit: document.getElementById('val-unit'),
    engBar: document.getElementById('eng-bar'),
    valGateway: document.getElementById('val-gateway'),
    valSlave: document.getElementById('val-slave'),
    valPulse: document.getElementById('val-pulse'),
    valHz: document.getElementById('val-hz'),
    valTime: document.getElementById('val-time'),
    valSource: document.getElementById('val-source'),
    gwPill: document.getElementById('gw-pill'),
    alarmTbody: document.getElementById('alarm-tbody'),
    canvas: document.getElementById('trend-chart'),
    btnSim: document.getElementById('btn-simulate'),
    btnAlarms: document.getElementById('btn-refresh-alarms'),
  };

  function setPill(node, text, level) {
    node.textContent = text;
    node.className = `pill ${level}`;
  }

  function updateGauge(ma) {
    const clamped = Math.max(0, Math.min(22, Number(ma) || 0));
    const pct = Math.max(0, Math.min(1, (clamped - 4) / 16));
    const arcLength = 251.2;
    el.gaugeArc.style.strokeDashoffset = (arcLength * (1 - pct)).toFixed(1);

    if (clamped < 3.8 || clamped > 20.5) {
      el.gaugeArc.style.stroke = '#ef4444';
    } else if (clamped >= 18.0) {
      el.gaugeArc.style.stroke = '#f59e0b';
    } else {
      el.gaugeArc.style.stroke = '#38bdf8';
    }
  }

  function applyTelemetry(d) {
    if (!d) return;
    const ma = Number(d.current_ma ?? 0);
    const ma2 = d.current_ma_ch2 != null ? Number(d.current_ma_ch2) : null;
    const eng = Number(d.eng_value ?? 0);
    const status = d.status || 'NORMAL';

    el.valMa.textContent = ma.toFixed(2);
    el.valMa2.textContent = ma2 != null ? `${ma2.toFixed(2)} mA` : '--.-- mA';
    el.valRaw.textContent = d.raw_value != null ? Math.round(d.raw_value) : '-';
    el.valEng.textContent = eng.toFixed(2);
    el.valUnit.textContent = d.eng_unit || 'bar';
    el.valGateway.textContent = d.gateway_id || 'stb-hg680p-01';
    el.valSlave.textContent = d.slave_id ?? 1;
    el.valPulse.textContent = d.pulse_count ?? 0;
    el.valHz.textContent = `${Number(d.pulse_hz ?? 0).toFixed(1)} Hz`;
    el.valSource.textContent = d.source || 'modbus-rtu';
    el.valTime.textContent = d.time ? new Date(d.time).toLocaleTimeString('id-ID') : '-';

    const pct = Math.max(0, Math.min(100, eng));
    el.engBar.style.width = `${pct.toFixed(1)}%`;

    updateGauge(ma);

    if (status === 'NORMAL') {
      setPill(el.sensorStatus, 'NORMAL', 'ok');
    } else if (status === 'HIGH_ALARM') {
      setPill(el.sensorStatus, status, 'warn');
    } else {
      setPill(el.sensorStatus, status, 'err');
    }

    setPill(el.gwPill, 'ONLINE', 'ok');

    history.push({ time: d.time, ma });
    if (history.length > MAX_POINTS) history.shift();
    drawChart();
  }

  function applyGatewayStatus(s) {
    if (!s) return;
    const st = (s.status || 'UNKNOWN').toUpperCase();
    const level = st === 'ONLINE' ? 'ok' : st === 'MODBUS_ERROR' ? 'warn' : 'err';
    setPill(el.gwPill, st, level);
  }

  function drawChart() {
    const canvas = el.canvas;
    const ctx = canvas.getContext('2d');
    const w = canvas.width;
    const h = canvas.height;
    const pad = { top: 20, right: 20, bottom: 28, left: 46 };

    ctx.clearRect(0, 0, w, h);

    // Grid horizontal (4, 8, 12, 16, 20 mA)
    const minY = 0;
    const maxY = 22;
    ctx.strokeStyle = '#1e293b';
    ctx.fillStyle = '#8b9bb8';
    ctx.font = '12px sans-serif';
    ctx.lineWidth = 1;

    [0, 4, 8, 12, 16, 20].forEach((val) => {
      const y = pad.top + ((maxY - val) / (maxY - minY)) * (h - pad.top - pad.bottom);
      ctx.beginPath();
      ctx.moveTo(pad.left, y);
      ctx.lineTo(w - pad.right, y);
      ctx.stroke();
      ctx.fillText(`${val}mA`, 6, y + 4);
    });

    if (history.length < 2) {
      ctx.fillStyle = '#8b9bb8';
      ctx.fillText('Menunggu stream data sensor dari STB HG680P...', pad.left + 20, h / 2);
      return;
    }

    const plotW = w - pad.left - pad.right;
    const plotH = h - pad.top - pad.bottom;

    // Area fill
    ctx.beginPath();
    history.forEach((pt, idx) => {
      const x = pad.left + (idx / (history.length - 1)) * plotW;
      const y = pad.top + ((maxY - Math.max(minY, Math.min(maxY, pt.ma))) / (maxY - minY)) * plotH;
      if (idx === 0) ctx.moveTo(x, y);
      else ctx.lineTo(x, y);
    });
    ctx.strokeStyle = '#38bdf8';
    ctx.lineWidth = 2.5;
    ctx.stroke();

    ctx.lineTo(pad.left + plotW, pad.top + plotH);
    ctx.lineTo(pad.left, pad.top + plotH);
    ctx.closePath();
    const grad = ctx.createLinearGradient(0, pad.top, 0, pad.top + plotH);
    grad.addColorStop(0, 'rgba(56, 189, 248, 0.30)');
    grad.addColorStop(1, 'rgba(56, 189, 248, 0.0)');
    ctx.fillStyle = grad;
    ctx.fill();
  }

  async function loadInitialData() {
    try {
      const [healthRes, histRes, gwRes, alarmRes] = await Promise.all([
        fetch('/api/v1/health'),
        fetch('/api/v1/telemetry?minutes=120&limit=60'),
        fetch('/api/v1/gateways'),
        fetch('/api/v1/alarms?limit=15'),
      ]);

      if (healthRes.ok) {
        const h = await healthRes.json();
        el.mqttStatus.textContent = `MQTT: ${h.mqtt}`;
        el.dbStatus.textContent = h.database;
      }

      if (histRes.ok) {
        const data = await histRes.json();
        history.length = 0;
        (data.items || []).forEach((item) => {
          history.push({ time: item.time, ma: Number(item.current_ma) });
        });
        if (data.items && data.items.length > 0) {
          applyTelemetry(data.items[data.items.length - 1]);
        } else {
          drawChart();
        }
      }

      if (gwRes.ok) {
        const gw = await gwRes.json();
        if (gw.items && gw.items.length > 0) {
          applyGatewayStatus(gw.items[0]);
        }
      }

      if (alarmRes.ok) {
        renderAlarms((await alarmRes.json()).items || []);
      }
    } catch (err) {
      console.error('Failed loading initial SCADA data:', err);
    }
  }

  function renderAlarms(items) {
    if (!items.length) {
      el.alarmTbody.innerHTML = '<tr><td colspan="4" class="muted center">Belum ada alarm tercatat</td></tr>';
      return;
    }
    el.alarmTbody.innerHTML = items
      .map((a) => {
        const t = new Date(a.time).toLocaleTimeString('id-ID');
        const cls = a.status === 'HIGH_ALARM' ? 'warn' : 'err';
        return `<tr>
          <td>${t}</td>
          <td>${a.gateway_id}</td>
          <td>${Number(a.current_ma).toFixed(2)} mA</td>
          <td><span class="pill ${cls}">${a.status}</span></td>
        </tr>`;
      })
      .join('');
  }

  async function refreshAlarms() {
    try {
      const res = await fetch('/api/v1/alarms?limit=15');
      if (res.ok) renderAlarms((await res.json()).items || []);
    } catch (e) {
      console.error(e);
    }
  }

  function connectWebSocket() {
    const proto = window.location.protocol === 'https:' ? 'wss:' : 'ws:';
    const wsUrl = `${proto}//${window.location.host}/ws`;
    const ws = new WebSocket(wsUrl);

    ws.onopen = () => {
      el.wsDot.className = 'dot online';
      el.wsStatus.textContent = 'WebSocket: Terhubung';
    };

    ws.onmessage = (evt) => {
      try {
        const msg = JSON.parse(evt.data);
        if (msg.type === 'snapshot' && Array.isArray(msg.data) && msg.data.length > 0) {
          applyTelemetry(msg.data[0]);
        } else if (msg.type === 'telemetry') {
          applyTelemetry(msg.data);
          if (msg.data && msg.data.status !== 'NORMAL') {
            refreshAlarms();
          }
        } else if (msg.type === 'status') {
          applyGatewayStatus(msg.data);
        }
      } catch (e) {
        console.error('WS parse error:', e);
      }
    };

    ws.onclose = () => {
      el.wsDot.className = 'dot offline';
      el.wsStatus.textContent = 'WebSocket: Terputus (reconnecting...)';
      setTimeout(connectWebSocket, 3000);
    };
  }

  el.btnSim.addEventListener('click', async () => {
    el.btnSim.disabled = true;
    try {
      await fetch('/api/v1/simulate', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ gateway_id: 'stb-hg680p-01' }),
      });
    } finally {
      el.btnSim.disabled = false;
    }
  });

  el.btnAlarms.addEventListener('click', refreshAlarms);

  const host = window.location.hostname || 'localhost';
  const linkGrafana = document.getElementById('link-grafana');
  const linkEmqx = document.getElementById('link-emqx');
  if (linkGrafana) linkGrafana.href = `http://${host}:3000`;
  if (linkEmqx) linkEmqx.href = `http://${host}:18083`;

  loadInitialData();
  connectWebSocket();
})();
