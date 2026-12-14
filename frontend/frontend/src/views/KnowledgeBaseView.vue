<script setup>
import { onMounted, reactive, ref } from 'vue'
import {
  BookOpen, FileUp, LoaderCircle, PencilLine, Plus, RefreshCw, Search, Trash2, X,
} from '@lucide/vue'
import PageHeader from '../components/PageHeader.vue'
import EmptyState from '../components/EmptyState.vue'
import StatusBadge from '../components/StatusBadge.vue'
import { api } from '../services/api'
import { formatDate } from '../utils/format'

const entries = ref([])
const categories = ref([])
const stats = ref({ entry_count: 0, chunk_count: 0, enabled: true })
const loading = ref(false)
const busy = ref(false)
const error = ref('')
const notice = ref('')

const filters = reactive({ query: '', category: '', status: 'active' })
const uploadMeta = reactive({ category: '', vendor: '', product_model: '', tags: '' })
const textForm = reactive({
  open: false, title: '', content: '', category: '', vendor: '', product_model: '', tags: '', note: '',
})
const editing = reactive({ id: '', title: '', category: 'other', vendor: '', product_model: '', tags: '', note: '', priority: 0 })
const preview = reactive({ open: false, entry: null, chunks: [] })
const probe = reactive({ open: false, query: '', models: '', result: null, loading: false })

const categoryLabel = (value) => categories.value.find((item) => item.value === value)?.label || value || '其他资料'
const coverageLabels = {
  registration: '注册证号', lifespan: '设计使用年限', consumables: '专机专用耗材', sme: '中小企业属性',
  service: '质保年限', price: '价格', transaction: '成交记录',
}

async function refresh() {
  loading.value = true
  error.value = ''
  try {
    const [list, meta] = await Promise.all([
      api.listKnowledge({ query: filters.query, category: filters.category, status_filter: filters.status, limit: 200 }),
      api.knowledgeStats(),
    ])
    entries.value = list.items
    stats.value = meta
  } catch (requestError) {
    error.value = requestError.message
  } finally {
    loading.value = false
  }
}

async function loadCategories() {
  try {
    const response = await api.knowledgeCategories()
    categories.value = response.items
  } catch {
    categories.value = []
  }
}

async function upload(event) {
  const files = [...event.target.files]
  if (!files.length) return
  busy.value = true
  error.value = ''
  notice.value = ''
  const duplicates = []
  try {
    for (const file of files) {
      const response = await api.uploadKnowledge(file, uploadMeta)
      if (response.duplicate) duplicates.push(response.entry.title)
    }
    notice.value = duplicates.length
      ? `已入库；${duplicates.length} 份内容重复，未重复创建：${duplicates.join('、')}`
      : `已入库 ${files.length} 份资料并建立检索片段。`
    await refresh()
  } catch (uploadError) {
    error.value = uploadError.message
  } finally {
    busy.value = false
    event.target.value = ''
  }
}

async function submitText() {
  if (!textForm.title.trim() || textForm.content.trim().length < 10) {
    error.value = '请填写标题，并输入至少 10 个字符的正文'
    return
  }
  busy.value = true
  error.value = ''
  try {
    const response = await api.createKnowledgeText({
      title: textForm.title, content: textForm.content, category: textForm.category || null,
      vendor: textForm.vendor || null, product_model: textForm.product_model || null,
      tags: textForm.tags, note: textForm.note,
    })
    notice.value = response.duplicate ? '内容与已有条目完全一致，未重复创建。' : '手工信息已入库。'
    Object.assign(textForm, { open: false, title: '', content: '', vendor: '', product_model: '', note: '' })
    await refresh()
  } catch (submitError) {
    error.value = submitError.message
  } finally {
    busy.value = false
  }
}

function startEdit(entry) {
  Object.assign(editing, {
    id: entry.id, title: entry.title, category: entry.category, vendor: entry.vendor || '',
    product_model: entry.product_model || '', tags: entry.tags || '', note: entry.note || '',
    priority: entry.priority || 0,
  })
}

async function saveEdit() {
  busy.value = true
  error.value = ''
  try {
    await api.updateKnowledge(editing.id, {
      title: editing.title, category: editing.category, vendor: editing.vendor || null,
      product_model: editing.product_model || null, tags: editing.tags, note: editing.note,
      priority: Number(editing.priority) || 0,
    })
    notice.value = '条目信息已更新。'
    editing.id = ''
    await refresh()
  } catch (saveError) {
    error.value = saveError.message
  } finally {
    busy.value = false
  }
}

async function remove(entry) {
  if (!window.confirm(`确认删除知识条目“${entry.title}”？其解析片段将一并移除，已生成的历史任务不受影响。`)) return
  busy.value = true
  try {
    await api.deleteKnowledge(entry.id)
    notice.value = '条目已删除。'
    await refresh()
  } catch (deleteError) {
    error.value = deleteError.message
  } finally {
    busy.value = false
  }
}

async function openPreview(entry) {
  preview.entry = entry
  preview.chunks = []
  preview.open = true
  try {
    const response = await api.knowledgeChunks(entry.id)
    preview.chunks = response.items
  } catch (previewError) {
    error.value = previewError.message
  }
}

async function runProbe() {
  if (!probe.query.trim() && !probe.models.trim()) {
    error.value = '请输入检索关键词或型号'
    return
  }
  probe.loading = true
  error.value = ''
  try {
    const models = probe.models.split(/[,，、\n]/).map((item) => item.trim()).filter(Boolean)
    const payload = models.length
      ? { requirement: { title: probe.query || '知识库检索测试', comparison_models: models }, limit: 10 }
      : { query: probe.query, limit: 10 }
    probe.result = await api.searchKnowledge(payload)
  } catch (probeError) {
    error.value = probeError.message
  } finally {
    probe.loading = false
  }
}

onMounted(async () => {
  await loadCategories()
  await refresh()
})
</script>

<template>
  <div class="knowledge-container">
    <PageHeader
      eyebrow="资料资产"
      title="知识库"
      description="人工维护院内资料：上传 DOCX、DOC、PDF、XLSX、XLS、TXT、MD、CSV 或直接录入文字，市场调研智能体会自动检索并用于补充参数、注册证、成交价等缺失信息。"
    />

    <!-- 工具栏 -->
    <div class="toolbar">
      <div class="toolbar-left">
        <label class="search-box">
          <Search :size="16" />
          <input v-model="filters.query" placeholder="按标题、标签、厂商或型号搜索" @keyup.enter="refresh" />
        </label>
        <select v-model="filters.category" class="filter-select" @change="refresh">
          <option value="">全部类型</option>
          <option v-for="item in categories" :key="item.value" :value="item.value">{{ item.label }}</option>
        </select>
        <select v-model="filters.status" class="filter-select" @change="refresh">
          <option value="active">启用中</option>
          <option value="archived">已归档</option>
          <option value="all">全部状态</option>
        </select>
      </div>
      <div class="toolbar-right">
        <span class="toolbar-count">共 {{ entries.length }} 条 · {{ stats.chunk_count || 0 }} 个片段</span>
        <button class="button secondary small" :disabled="loading" @click="refresh">
          <RefreshCw :size="14" /> 刷新
        </button>
      </div>
    </div>

    <!-- 资料上传区 -->
    <section class="panel">
      <div class="panel-heading flex-between">
        <div>
          <h3>入库资料</h3>
          <p>支持多选批量上传；同名内容不会重复入库。旧版 DOC/XLS 需配置 LIBREOFFICE_PATH 自动转换。</p>
        </div>
        <div class="page-actions">
          <label class="button secondary small upload-btn">
            <FileUp :size="14" />{{ busy ? '正在处理' : '上传文件' }}
            <input type="file" multiple accept=".docx,.doc,.pdf,.xlsx,.xls,.txt,.md,.csv" :disabled="busy" @change="upload" />
          </label>
          <button class="button primary small" @click="textForm.open = !textForm.open">
            <Plus :size="14" /> 手工录入
          </button>
        </div>
      </div>

      <div class="form-grid">
        <label class="field"><span>资料类型（应用于本次上传）</span>
          <select v-model="uploadMeta.category">
            <option value="">自动判断</option>
            <option v-for="item in categories" :key="item.value" :value="item.value">{{ item.label }}</option>
          </select>
        </label>
        <label class="field"><span>厂商（可选）</span><input v-model="uploadMeta.vendor" placeholder="如：迈瑞" /></label>
        <label class="field"><span>型号（可选）</span><input v-model="uploadMeta.product_model" placeholder="如：TE9" /></label>
        <label class="field"><span>标签（可选）</span><input v-model="uploadMeta.tags" placeholder="逗号分隔，便于检索" /></label>
      </div>

      <!-- 手工录入表单 -->
      <div v-if="textForm.open" class="manual-entry">
        <div class="panel-heading flex-between">
          <div><h3>手工录入信息</h3><p>适合直接粘贴注册证号、成交单价、质保承诺等短文本，无需准备文件。</p></div>
          <button class="icon-button" @click="textForm.open = false"><X :size="16" /></button>
        </div>
        <div class="form-grid mb-16">
          <label class="field"><span>标题</span><input v-model="textForm.title" placeholder="如：迈瑞 TE9 注册证信息" /></label>
          <label class="field"><span>资料类型</span>
            <select v-model="textForm.category">
              <option value="">自动判断</option>
              <option v-for="item in categories" :key="item.value" :value="item.value">{{ item.label }}</option>
            </select>
          </label>
          <label class="field"><span>厂商</span><input v-model="textForm.vendor" placeholder="如：迈瑞" /></label>
          <label class="field"><span>型号</span><input v-model="textForm.product_model" placeholder="如：TE9" /></label>
        </div>
        <label class="field mb-16"><span>正文（将作为可引用证据原文）</span><textarea v-model="textForm.content" rows="4" placeholder="例如：注册人名称：深圳迈瑞生物医疗电子股份有限公司；注册证编号：粤械注准2023206xxxx；..."></textarea></label>
        <label class="field mb-16"><span>备注（内部说明，不作为证据）</span><input v-model="textForm.note" placeholder="如：来自 2026 年厂家彩页" /></label>
        <div class="form-actions">
          <button class="button primary small" :disabled="busy" @click="submitText">保存条目</button>
        </div>
      </div>

      <p v-if="error" class="form-error">{{ error }}</p>
      <p v-if="notice" class="notice-bar">{{ notice }}</p>
    </section>

    <!-- 数据表格与检索测试 -->
    <div class="panel table-panel">
      <div class="panel-heading flex-between">
        <div><h3>已入库知识</h3><p>每条资料均被切分为可定位片段，智能体引用时会标注文档与片段编号。</p></div>
        <button class="button ghost small" @click="probe.open = !probe.open">
          <Search :size="14" /> 检索测试
        </button>
      </div>

      <!-- 检索测试面板 -->
      <div v-if="probe.open" class="probe-panel">
        <div class="form-grid mb-16">
          <label class="field"><span>检索关键词或需求标题</span><input v-model="probe.query" placeholder="如：便携式彩超 探头频率" /></label>
          <label class="field"><span>型号（逗号分隔，可选）</span><input v-model="probe.models" placeholder="如：迈瑞 TE9, 华声 Carnation" /></label>
        </div>
        <div class="form-actions mb-16">
          <button class="button primary small" :disabled="probe.loading" @click="runProbe">
            <LoaderCircle v-if="probe.loading" class="spin" :size="14" /><Search v-else :size="14" /> 执行检索
          </button>
        </div>

        <div v-if="probe.result" class="probe-result">
          <div class="tag-list mb-12">
            <span v-for="(value, key) in probe.result.coverage" :key="key" :class="['coverage-chip', value.covered ? 'covered' : '']">
              {{ coverageLabels[key] || key }}{{ value.covered ? ' 可补充' : ' 缺' }}
            </span>
          </div>
          <p v-if="!probe.result.items.length" class="inline-empty">未命中片段，可调整关键词或先录入资料。</p>
          <article v-for="item in probe.result.items" :key="item.chunk_id" class="probe-hit">
            <header>
              <strong>{{ item.title }}</strong>
              <small>{{ categoryLabel(item.category) }} · 相关度 {{ item.score }} · 命中：{{ item.matched_terms.join('、') }}</small>
            </header>
            <p>{{ item.content.slice(0, 260) }}{{ item.content.length > 260 ? '…' : '' }}</p>
          </article>
        </div>
      </div>

      <!-- 表格 -->
      <table v-if="entries.length">
        <thead>
          <tr><th>标题</th><th>类型</th><th>厂商 / 型号</th><th>片段</th><th>状态</th><th>更新时间</th><th>操作</th></tr>
        </thead>
        <tbody>
          <tr v-for="entry in entries" :key="entry.id">
            <td>
              <strong>{{ entry.title }}</strong>
              <div class="cell-sub">{{ entry.filename }} · {{ Math.ceil(entry.size_bytes / 1024) }} KB <span v-if="entry.document_status === 'needs_ocr'"> · 含扫描页待 OCR</span></div>
            </td>
            <td>{{ entry.category_label }}</td>
            <td>{{ [entry.vendor, entry.product_model].filter(Boolean).join(' / ') || '—' }}</td>
            <td>{{ entry.chunk_count }}</td>
            <td><StatusBadge :status="entry.status === 'active' ? 'completed' : 'needs_review'" :label="entry.status === 'active' ? '启用' : '已归档'" /></td>
            <td>{{ formatDate(entry.updated_at || entry.created_at) }}</td>
            <td class="row-actions">
              <button class="icon-button" title="查看片段" @click="openPreview(entry)"><BookOpen :size="16" /></button>
              <button class="icon-button" title="编辑信息" @click="startEdit(entry)"><PencilLine :size="16" /></button>
              <button class="icon-button danger-icon" title="删除" @click="remove(entry)"><Trash2 :size="16" /></button>
            </td>
          </tr>
        </tbody>
      </table>
      <EmptyState v-else title="知识库暂无资料" description="上传产品彩页、注册证、历史成交公告或直接录入文字，市场调研时会自动检索补充。" />
    </div>

    <!-- 编辑面板 -->
    <section v-if="editing.id" class="panel mt-24">
      <div class="panel-heading flex-between">
        <div><h3>编辑条目信息</h3><p>仅修改元数据，不改变已解析的原文片段。</p></div>
        <button class="icon-button" @click="editing.id = ''"><X :size="16" /></button>
      </div>
      <div class="form-grid mb-16">
        <label class="field"><span>标题</span><input v-model="editing.title" /></label>
        <label class="field"><span>资料类型</span>
          <select v-model="editing.category">
            <option v-for="item in categories" :key="item.value" :value="item.value">{{ item.label }}</option>
          </select>
        </label>
        <label class="field"><span>厂商</span><input v-model="editing.vendor" /></label>
        <label class="field"><span>型号</span><input v-model="editing.product_model" /></label>
        <label class="field"><span>标签</span><input v-model="editing.tags" /></label>
        <label class="field"><span>优先级（0-9）</span><input v-model.number="editing.priority" type="number" min="0" max="9" /></label>
      </div>
      <label class="field mb-16"><span>备注</span><input v-model="editing.note" /></label>
      <div class="form-actions">
        <button class="button primary small" :disabled="busy" @click="saveEdit">保存更改</button>
      </div>
    </section>

    <!-- 预览片段面板 -->
    <section v-if="preview.open" class="panel mt-24">
      <div class="panel-heading flex-between">
        <div><h3>{{ preview.entry?.title }} · 解析片段</h3><p>共 {{ preview.chunks.length }} 个片段，智能体按相关度选取。</p></div>
        <button class="icon-button" @click="preview.open = false"><X :size="16" /></button>
      </div>
      <article v-for="chunk in preview.chunks" :key="chunk.chunk_id" class="probe-hit">
        <header><strong>{{ chunk.section || '正文' }}</strong><small>#{{ chunk.chunk_id }}</small></header>
        <p>{{ chunk.content }}</p>
      </article>
    </section>
  </div>
</template>

<style scoped>
/* ==============================================
   精简的布局辅助类 (颜色/边框由全局定义)
   ============================================== */
.knowledge-container { display: flex; flex-direction: column; gap: 24px; }

/* 工具栏 */
.toolbar { display: flex; justify-content: space-between; align-items: center; gap: 16px; flex-wrap: wrap; }
.toolbar-left { display: flex; align-items: center; gap: 12px; flex-wrap: wrap; }
.toolbar-right { display: flex; align-items: center; gap: 16px; }
.toolbar-count { font-size: 14px; color: var(--color-slate, #64748b); }
.filter-select { height: 38px; padding: 0 12px; border-radius: var(--radius-inputs, 8px); border: 1px solid #d1d5db; background: #fff; font-size: 14px; outline: none; }
.filter-select:focus { border-color: var(--color-corporate-blue, #1e40af); box-shadow: var(--focus-ring); }

/* 按钮隐藏原生 input */
.upload-btn input[type="file"] { display: none; }

/* 录入与检索面板 */
.manual-entry, .probe-panel { padding: 24px; border-radius: var(--radius-cards, 12px); background: var(--color-slate-mist, #f8fafc); border: 1px solid var(--border-light, #e5e7eb); margin-bottom: 24px; }
.probe-result { display: flex; flex-direction: column; gap: 12px; }

/* 片段高亮卡片 */
.probe-hit { padding: 16px; border-radius: var(--radius-buttons, 8px); background: #fff; border: 1px solid var(--border-light, #e5e7eb); }
.probe-hit header { display: flex; justify-content: space-between; align-items: baseline; gap: 12px; margin-bottom: 8px; }
.probe-hit header strong { font-size: 14px; color: var(--text-main, #0f172a); }
.probe-hit p { margin: 0; color: var(--color-slate, #64748b); font-size: 13px; line-height: 1.65; }
.probe-hit small { color: #94a3b8; font-size: 12px; }

/* 覆盖度标签 */
.coverage-chip { padding: 4px 10px; border-radius: 6px; background: #f1f5f9; color: var(--color-slate, #64748b); font-size: 12px; font-weight: 500; border: 1px solid transparent; }
.coverage-chip.covered { background: #eff6ff; color: var(--color-corporate-blue, #1e40af); border-color: #bfdbfe; }

/* 表格操作区 */
.row-actions { display: flex; gap: 4px; }
.cell-sub { display: block; font-size: 12px; color: var(--color-slate, #64748b); margin-top: 4px; }

/* 工具类 */
.flex-between { display: flex; justify-content: space-between; align-items: flex-start; gap: 16px; }
.mb-12 { margin-bottom: 12px; } .mb-16 { margin-bottom: 16px; } .mt-24 { margin-top: 24px; }
</style>