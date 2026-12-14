<script setup>
import { computed, nextTick, onMounted, reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import {
  ArrowLeft, LoaderCircle, Plus, RotateCcw, Trash2, X,
} from '@lucide/vue'
import PageHeader from '../components/PageHeader.vue'
import StatusBadge from '../components/StatusBadge.vue'
import ArtifactDownloads from '../components/ArtifactDownloads.vue'
import EmptyState from '../components/EmptyState.vue' // 补充了空状态组件防白屏
import { api, waitForTask } from '../services/api'
import {
  attachProjectTask, getProject, recordDocument, recordTask, workspace,
} from '../state/workspace'

const route = useRoute()
const router = useRouter()
const project = computed(() => getProject(route.params.id))
const busy = ref(false)
const uploadBusy = ref(false)
const error = ref('')
const taskStatus = ref('')
const resultBundle = ref(project.value?.tasks?.market_research?.result || null)
const uploadedDocs = ref(workspace.documents.filter((item) => item.projectId === route.params.id))
const weights = reactive({ price: 40, performance: 40, service: 20, adjustment_reason: '' })
const candidates = reactive([])
const namedModels = ref('')
const useKnowledge = ref(true)
const searchRegions = ref('')
const hospitalLevel = ref('')
const origin = ref('any')
const functionsText = ref((project.value?.functions || []).join('\n'))
const serviceText = ref((project.value?.serviceRequirements || []).join('\n'))
const indicators = reactive((project.value?.indicators || []).map((item) => ({ ...item })))

const activeTaskId = ref(route.query.task ? String(route.query.task) : '')
const serverTasks = ref([])
const serverTaskBusy = ref(false)
const restoreBusy = ref(false)
const restoreError = ref('')
const manualTaskId = ref('')
const reviewItemsError = ref('')

const reviewTaskId = computed(
  () => resultBundle.value?.task?.id || activeTaskId.value
    || project.value?.tasks?.market_research?.id || '',
)
const reviewOpen = ref(false)
const reviewLoading = ref(false)
const reviewBusy = ref(false)
const reviewError = ref('')
const reviewNotice = ref('')
const reviewItems = ref([])
const reviewHistory = ref([])
const reviewDocs = ref([])
const reviewUploadBusy = ref(false)
const reviewConclusion = ref('accepted')
const reviewForm = reactive({ reviewer: '', reason: '' })
const conclusionOptions = [
  { value: 'accepted', label: '已核实，接受系统结论' },
  { value: 'rejected', label: '不采纳该结论' },
  { value: 'needs_evidence', label: '仍需补充资料' },
]

const weightTotal = computed(() => weights.price + weights.performance + weights.service)
const research = computed(() => resultBundle.value?.result?.web_research || {})
const knowledge = computed(() => resultBundle.value?.result?.knowledge_base || {})
const knowledgeCoverage = computed(() => Object.entries(knowledge.value.coverage || {})
  .filter(([, value]) => value?.covered)
  .map(([key, value]) => ({ key, label: value.label || key })))
const sources = computed(() => resultBundle.value?.result?.evidence || [])
const webSources = computed(() => sources.value.filter((item) => item.url))
const documentSources = computed(() => sources.value.filter((item) => !item.url))
const historicalTransactions = computed(
  () => resultBundle.value?.result?.historical_transactions || [],
)
const comparisonRows = computed(() => resultBundle.value?.result?.candidate_comparison || [])
const candidateProducts = computed(() => resultBundle.value?.result?.candidate_products || [])
const factText = (value) => {
  if (value === true) return '支持'
  if (value === false) return '不支持'
  if (typeof value === 'number' && value >= 1000) return `¥${value.toLocaleString('zh-CN')}`
  const text = String(value ?? '').trim()
  return text.length > 90 ? `${text.slice(0, 90)}…` : text
}
const priceSourceLabel = {
  current_quote: '厂商当前报价',
  historical_award: '历史成交参考价',
  manual: '人工录入',
}
const manualInputs = reactive({})
const truthyValues = new Set(['是', '有', '支持', '满足', '符合', 'true', 'yes'])
const falsyValues = new Set(['否', '无', '不支持', '不满足', '不符合', 'false', 'no'])
const gapCategory = (entry) => {
  if (entry.category && entry.category !== 'technical') return entry.category
  const fact = (entry.product.facts || []).find((item) => item.name === entry.name)
  if (fact?.category) return fact.category
  if (entry.name?.includes('价格') || entry.name?.includes('报价')) return 'price'
  if (['质保', '保修', '服务', '售后'].some((word) => entry.name?.includes(word))) return 'service'
  return 'technical'
}
const booleanRequirements = computed(() => {
  const requirement = resultBundle.value?.result?.requirement || {}
  return new Set([...(requirement.functions || []), ...(requirement.service_requirements || [])])
})
const manualGaps = computed(() => candidateProducts.value.flatMap((product) =>
  (product.assessments || [])
    .filter((item) => item.required && item.status !== 'met')
    .map((item) => ({
      key: `${product.vendor_name}|${product.product_name}|${item.name}`,
      product,
      name: item.name,
      category: gapCategory({ product, name: item.name, category: item.category }),
      boolean: item.kind === 'boolean' || item.target === true || booleanRequirements.value.has(item.name),
      origin: item.name?.includes('产地'),
      reason: item.reason,
    }))))
const manualValue = (entry) => {
  const raw = String(manualInputs[entry.key] ?? '').trim()
  if (!raw) return null
  if (entry.category === 'price') {
    const amount = Number(raw.replace(/[,，\s]/g, ''))
    return Number.isFinite(amount) && amount > 0 ? amount : null
  }
  const lowered = raw.toLowerCase()
  if (truthyValues.has(lowered)) return true
  if (falsyValues.has(lowered)) return false
  return raw
}
const manualProducts = (note) => {
  const grouped = new Map()
  manualGaps.value.forEach((entry) => {
    const value = manualValue(entry)
    if (value === null || value === '') return
    const key = `${entry.product.vendor_name}|${entry.product.product_name}`
    if (!grouped.has(key)) {
      grouped.set(key, {
        vendor_name: entry.product.vendor_name,
        product_name: entry.product.product_name,
        facts: [],
      })
    }
    grouped.get(key).facts.push({
      name: entry.name, value, unit: entry.category === 'price' ? 'CNY' : null,
      category: entry.category, manual: true, note, evidence: [],
    })
  })
  return [...grouped.values()]
}
const parameterRows = computed(() => {
  const products = candidateProducts.value
  const categoryOrder = { technical: 0, service: 1, price: 2, identity: 3 }
  const names = new Map()
  products.forEach((product) => {
    (product.facts || []).forEach((fact) => {
      if (fact?.name && !names.has(fact.name)) {
        names.set(fact.name, { name: fact.name, category: fact.category || 'technical', index: names.size })
      }
    })
  })
  const rows = [...names.values()].sort((left, right) =>
    ((categoryOrder[left.category] ?? 9) - (categoryOrder[right.category] ?? 9)) || left.index - right.index)
  return rows.map((row) => ({
    ...row,
    cells: products.map((product) => {
      const hits = (product.facts || []).filter(
        (fact) => fact.name === row.name && fact.value !== null && fact.value !== undefined && fact.value !== '',
      )
      const cited = hits.find((fact) => (fact.evidence || []).length)
      const fact = cited || hits[0]
      const reference = cited?.evidence?.[0]
      return {
        value: fact ? factText(fact.value) : '',
        status: cited ? 'supported' : fact ? 'uncited' : 'missing',
        quote: reference?.quote || '',
        source: reference?.filename || reference?.title || reference?.url || '',
      }
    }),
  }))
})
const researchWarnings = computed(() => {
  const entries = research.value.errors || []
  const legacyFetchErrors = entries.filter((item) => item === 'fetch_page: HTTPStatusError')
  const otherErrors = entries.filter((item) => item !== 'fetch_page: HTTPStatusError')
  if (legacyFetchErrors.length) {
    otherErrors.unshift(`${legacyFetchErrors.length} 个网页正文无法读取（HTTP 状态异常），已跳过；可打开来源链接人工核验。`)
  }
  return otherErrors
})
const researchModeLabel = computed(() => ({
  disabled: '自动检索未启用',
  deterministic_tools: '模拟模式 · 仅搜索',
  langchain_tool_agent: '智能检索与抽取已完成',
  langchain_structured_extraction: '真实模型 · 已抽取',
}[research.value.mode] || '等待调研'))
const emptyRankingMessage = computed(() => {
  if (research.value.mode === 'deterministic_tools') {
    return '模拟模式只返回搜索线索，不抽取产品。请切换真实模型，或补充已核验产品。'
  }
  if (research.value.mode === 'disabled') {
    return '自动搜索未启用，且暂无合格候选产品。请上传资料或补充已核验产品。'
  }
  if (comparisonRows.value.length) {
    return '产品调研表已生成。综合评分所需的报价、参数或服务证据尚不完整，暂不显示排名。'
  }
  return '真实模型已完成检索，但尚无满足要求且证据充分的产品。搜索链接仅供核验，不能直接作为排名依据。'
})
const sourceTypeLabel = {
  products: '产品型号', vendors: '主流厂商', transactions: '历史成交', prices: '网页报价线索',
}

function blankCandidate() {
  return { product_name: '', vendor_name: '' }
}

function parseList(text) {
  return [...new Set(text.split(/[,，、\n]/).map((value) => value.trim()).filter(Boolean))]
}

function indicatorTarget(value) {
  const text = String(value).trim()
  if (['是', '支持', 'true'].includes(text.toLowerCase())) return true
  if (['否', '不支持', 'false'].includes(text.toLowerCase())) return false
  return /^\d+(\.\d+)?$/.test(text) ? Number(text) : text
}

async function upload(event) {
  const files = [...event.target.files]
  if (!files.length) return
  uploadBusy.value = true
  error.value = ''
  try {
    for (const file of files) {
      const document = await api.uploadDocument(file)
      uploadedDocs.value.push(document)
      recordDocument(document, project.value.id)
    }
  } catch (uploadError) {
    error.value = uploadError.message
  } finally {
    uploadBusy.value = false
    event.target.value = ''
  }
}

async function runResearch() {
  if (weightTotal.value !== 100) {
    error.value = '评分权重合计必须为 100%'
    return
  }
  busy.value = true
  error.value = ''
  taskStatus.value = 'pending'
  try {
    const payload = {
      requirement: {
        title: project.value.title,
        functions: parseList(functionsText.value),
        indicators: indicators.filter((item) => item.name?.trim() && String(item.target ?? '').trim()).map(
          (item) => ({ name: item.name.trim(), operator: item.operator || '=', target: indicatorTarget(item.target),
                       unit: item.unit?.trim() || null, required: item.required !== false }),
        ),
        budget_min: project.value.budgetMin || null,
        budget_max: project.value.budgetMax || null,
        service_requirements: parseList(serviceText.value),
        comparison_models: parseList(namedModels.value),
        search_filters: {
          regions: parseList(searchRegions.value),
          hospital_level: hospitalLevel.value.trim() || null,
          origin: origin.value,
        },
      },
      document_ids: uploadedDocs.value.map((item) => item.id),
      use_knowledge_base: useKnowledge.value,
      weights: {
        price: weights.price / 100,
        performance: weights.performance / 100,
        service: weights.service / 100,
        adjustment_reason: weights.adjustment_reason || null,
      },
      candidate_products: candidates.filter((item) => item.product_name && item.vendor_name).map(
        (item) => ({
          product_name: item.product_name,
          vendor_name: item.vendor_name,
          source_document_ids: uploadedDocs.value.map((document) => document.id),
        }),
      ),
    }
    const task = await api.createMarketResearch(payload)
    recordTask(task, project.value.id)
    const bundle = await waitForTask(task.id, (current) => {
      taskStatus.value = current.status
      recordTask(current, project.value.id)
    })
    resultBundle.value = bundle
    recordTask(bundle.task, project.value.id, bundle)
    attachProjectTask(project.value.id, 'market_research', task.id, bundle)
    activeTaskId.value = task.id
    await loadReviewItems()
  } catch (runError) {
    error.value = runError.message
  } finally {
    busy.value = false
  }
}

async function loadReviewItems() {
  if (!reviewTaskId.value) return
  reviewItemsError.value = ''
  try {
    const data = await api.getTaskReviews(reviewTaskId.value)
    reviewItems.value = data.items || []
    reviewHistory.value = data.history || []
  } catch (reviewLoadError) {
    reviewItemsError.value = reviewLoadError.message
  }
}

async function loadTask(taskId, { silent = false } = {}) {
  if (!taskId) return null
  if (!silent) {
    restoreBusy.value = true
    restoreError.value = ''
  }
  try {
    const bundle = await api.getTaskResult(taskId)
    activeTaskId.value = taskId
    resultBundle.value = bundle
    if (project.value) {
      recordTask(bundle.task, project.value.id, bundle)
      attachProjectTask(project.value.id, 'market_research', taskId, bundle)
    }
    await loadReviewItems()
    if (!silent) {
      await nextTick()
      document.querySelector('.result-section')?.scrollIntoView({ behavior: 'smooth', block: 'start' })
    }
    return bundle
  } catch (loadError) {
    if (!silent) restoreError.value = loadError.message
    return null
  } finally {
    if (!silent) restoreBusy.value = false
  }
}

async function loadServerTasks() {
  serverTaskBusy.value = true
  restoreError.value = ''
  try {
    serverTasks.value = await api.listTasks({ task_type: 'market_research', limit: 20 })
    const projectTitle = (project.value?.title || '').trim()
    if (projectTitle) {
      serverTasks.value = [...serverTasks.value].sort((left, right) => {
        const score = (task) => (task.title || '').trim() === projectTitle ? 0
          : (task.title || '').includes(projectTitle) ? 1 : 2
        return score(left) - score(right)
      })
    }
  } catch (listError) {
    restoreError.value = listError.message
  } finally {
    serverTaskBusy.value = false
  }
}

onMounted(async () => {
  const queryTask = route.query.task ? String(route.query.task) : ''
  const savedTask = project.value?.tasks?.market_research?.id || ''
  const candidate = queryTask || (resultBundle.value ? '' : savedTask)
  if (candidate) await loadTask(candidate, { silent: true })
  if (reviewTaskId.value && !reviewItems.value.length) await loadReviewItems()
  if (!resultBundle.value) await loadServerTasks()
})

async function openReviewPanel() {
  if (!reviewTaskId.value) return
  reviewOpen.value = true
  reviewLoading.value = true
  reviewError.value = ''
  reviewNotice.value = ''
  try {
    const data = await api.getTaskReviews(reviewTaskId.value)
    reviewItems.value = data.items || []
    reviewHistory.value = data.history || []
  } catch (reviewLoadError) {
    reviewError.value = reviewLoadError.message
  } finally {
    reviewLoading.value = false
  }
}

function closeReviewPanel() {
  reviewOpen.value = false
  reviewError.value = ''
}

async function uploadReviewFiles(event) {
  const files = Array.from(event.target.files || [])
  if (!files.length) return
  reviewUploadBusy.value = true
  reviewError.value = ''
  try {
    for (const file of files) {
      const document = await api.uploadDocument(file)
      reviewDocs.value.push(document)
      recordDocument(document, project.value.id)
    }
  } catch (uploadError) {
    reviewError.value = uploadError.message
  } finally {
    reviewUploadBusy.value = false
    event.target.value = ''
  }
}

function removeReviewDoc(index) {
  reviewDocs.value.splice(index, 1)
}

async function submitReview() {
  const reviewer = reviewForm.reviewer.trim()
  const reason = reviewForm.reason.trim()
  if (!reviewer) {
    reviewError.value = '请填写复核人姓名'
    return
  }
  if (!reason) {
    reviewError.value = '请填写复核说明（本次判断依据）'
    return
  }
  if (!reviewItems.value.length && !reviewDocs.value.length) {
    if (!manualGaps.value.length || !Object.values(manualInputs).some((value) => String(value || '').trim())) {
      reviewError.value = '没有可提交的复核内容：请补充资料、填写人工取值或确认复核项'
      return
    }
  }
  reviewBusy.value = true
  reviewError.value = ''
  reviewNotice.value = ''
  try {
    const task = await api.submitTaskReview(reviewTaskId.value, {
      reviewer,
      reason,
      decisions: reviewItems.value.map((item) => ({
        review_item_id: item.id, decision: reviewConclusion.value, reason,
      })),
      document_ids: reviewDocs.value.map((document) => document.id),
      candidate_products: manualProducts(reason),
    })
    recordTask(task, project.value.id)
    reviewNotice.value = '复核已提交，正在按补充资料重新生成结果…'
    const bundle = await waitForTask(task.id, (current) => recordTask(current, project.value.id))
    resultBundle.value = bundle
    recordTask(bundle.task, project.value.id, bundle)
    attachProjectTask(project.value.id, 'market_research', task.id, bundle)
    reviewDocs.value = []
    reviewForm.reason = ''
    reviewItems.value = []
    Object.keys(manualInputs).forEach((key) => { delete manualInputs[key] })
    reviewNotice.value = '复核已生效，已按你的补充资料生成新一版结果。'
  } catch (reviewSubmitError) {
    reviewError.value = reviewSubmitError.message
  } finally {
    reviewBusy.value = false
  }
}
</script>

<template>
  <div v-if="project">
    <PageHeader
      eyebrow="智能体 01"
      title="自动市场调研与产品对比"
      :description="`${project.title} · 自动搜索产品、厂商与历史成交，并结合院内资料形成可追溯对比。`"
    >
      <button class="button secondary" @click="router.push(`/projects/${project.id}`)">
        <ArrowLeft :size="16" /> 项目详情
      </button>
    </PageHeader>

    <div class="notice-bar">
      <strong>自动网络调研</strong>
      <span>指定型号时逐个检索产品和成交公告；网页正文中的价格、参数和服务须有可定位的原文，才能进入正式排名。</span>
    </div>

    <div class="workspace-layout">
      <div class="workspace-primary">
        <!-- 1. 自动调研范围 -->
        <section class="panel">
          <div class="panel-heading">
            <div><h3>自动调研范围</h3><p>可指定型号逐个检索；留空时进行开放式市场搜索。</p></div>
          </div>
          <div class="form-grid">
            <label class="field span-2">
              <span>指定对比型号</span>
              <textarea v-model="namedModels" rows="2" placeholder="每行一个，例如：迈瑞 TE9&#10;华声 Carnation&#10;西门子 ACUSON Maple S"></textarea>
            </label>
            <label class="field"><span>优先地区</span><input v-model="searchRegions" placeholder="江苏、浙江、上海" /></label>
            <label class="field"><span>医院等级</span><input v-model="hospitalLevel" placeholder="例如：三级医院" /></label>
            <label class="field">
              <span>产地范围</span>
              <select v-model="origin">
                <option value="any">不限</option><option value="domestic">国产</option><option value="imported">进口</option>
              </select>
            </label>
          </div>

          <div class="section-divider"></div>

          <div class="panel-heading flex-between">
            <div><h3>本次调研指标</h3><p>从项目需求带入，可在发起 Agent1 前补充；未提供的阈值不会自动编造。</p></div>
            <button class="button secondary small" @click="indicators.push({ name: '', operator: '=', target: '', unit: '', required: true })">
              <Plus :size="14" /> 添加指标
            </button>
          </div>

          <div class="form-grid mb-16">
            <label class="field span-2"><span>功能诉求（每行一项）</span><textarea v-model="functionsText" rows="2" placeholder="例如：平板式屏幕"></textarea></label>
            <label class="field span-2"><span>服务与维保要求（每行一项）</span><textarea v-model="serviceText" rows="2" placeholder="例如：至少一年整机质保"></textarea></label>
          </div>

          <div v-for="(item, index) in indicators" :key="index" class="indicator-row">
            <label class="field"><span>指标名称</span><input v-model="item.name" placeholder="例如：屏幕尺寸" /></label>
            <label class="field"><span>比较方式</span>
              <select v-model="item.operator">
                <option value=">=">≥</option><option value="<=">≤</option><option value="=">等于</option><option value="contains">包含</option>
              </select>
            </label>
            <label class="field"><span>目标值</span><input v-model="item.target" placeholder="数值或“是”" /></label>
            <label class="field"><span>单位</span><input v-model="item.unit" placeholder="例如：英寸" /></label>
            <label class="field checkbox-field"><input v-model="item.required" type="checkbox" /><span>必达</span></label>
            <button class="icon-button danger-icon" @click="indicators.splice(index, 1)"><Trash2 :size="16" /></button>
          </div>

          <div class="research-plan-grid">
            <article>
              <strong>产品型号检索</strong>
              <small>查找产品、型号、技术参数与生产厂商</small>
            </article>
            <article>
              <strong>按型号读取来源</strong>
              <small>优先保留每个指定型号的产品来源</small>
            </article>
            <article>
              <strong>价格与历史成交检索</strong>
              <small>查找电商或供应商公开标价，以及可核验的成交单价；两类价格分开显示</small>
            </article>
          </div>
        </section>

        <!-- 2. 院内与厂商资料 -->
        <section class="panel">
          <div class="panel-heading flex-between">
            <div><h3>院内与厂商资料</h3><p>上传的 DOCX、PDF、XLSX 会与网络来源一起参与检索和佐证。</p></div>
            <label class="button secondary small upload-button">
              {{ uploadBusy ? '正在解析' : '选择文件上传' }}
              <input type="file" multiple accept=".docx,.pdf,.xlsx" :disabled="uploadBusy" @change="upload" />
            </label>
          </div>
          <div v-if="uploadedDocs.length" class="uploaded-list">
            <div v-for="document in uploadedDocs" :key="document.id">
              <div><strong>{{ document.filename }}</strong><small>{{ Math.ceil(document.size_bytes / 1024) }} KB · {{ document.status === 'needs_ocr' ? '含扫描页，需 OCR' : '已解析' }}</small></div>
              <StatusBadge :status="document.status === 'needs_ocr' ? 'needs_review' : 'completed'" :label="document.status === 'needs_ocr' ? '待 OCR' : '可检索'" />
            </div>
          </div>
          <p v-else class="inline-empty">未上传本地资料。系统仍会执行网络调研，但建议补充产品彩页、历史采购资料或科室论证材料。</p>

          <div class="knowledge-strip">
            <div class="knowledge-text">
              <strong>知识库自动补充</strong>
              <small>{{ useKnowledge ? '按型号与指标自动检索院内知识库，用于补齐参数、注册证、成交价等字段' : '本次已关闭：仅使用上传资料与网络检索' }}</small>
            </div>
            <label class="checkbox-field"><input v-model="useKnowledge" type="checkbox" /><span>启用知识库</span></label>
            <router-link class="text-button" to="/knowledge">管理知识库</router-link>
          </div>
        </section>

        <!-- 3. 人工补充候选产品 -->
        <section class="panel">
          <div class="panel-heading flex-between">
            <div><h3>人工补充候选产品</h3><p>仅补充厂商和型号；进入排名仍须上传可定位的报价、参数和服务证据。</p></div>
            <button class="button secondary small" @click="candidates.push(blankCandidate())"><Plus :size="14" /> 添加产品</button>
          </div>
          <p v-if="!candidates.length" class="inline-empty">无需预先录入候选产品。若自动检索未形成合格产品，可在此补充已核验的型号与参数。</p>
          <div v-else class="candidate-list">
            <article v-for="(item, index) in candidates" :key="index" class="candidate-card">
              <header>
                <span>人工候选产品 {{ index + 1 }}</span>
                <button class="icon-button danger-icon" @click="candidates.splice(index, 1)"><Trash2 :size="16" /></button>
              </header>
              <div class="form-grid">
                <label class="field"><span>产品名称</span><input v-model="item.product_name" placeholder="品牌与型号" /></label>
                <label class="field"><span>厂商名称</span><input v-model="item.vendor_name" placeholder="生产或供应厂商" /></label>
              </div>
            </article>
          </div>
        </section>
      </div>

      <!-- 侧边栏：评分权重 -->
      <aside class="workspace-aside">
        <section class="panel sticky-panel">
          <div class="panel-heading flex-between">
            <div><h3>评分权重</h3><p>应用于自动抽取与人工补充的合格产品</p></div>
            <strong :class="['weight-total', { invalid: weightTotal !== 100 }]">{{ weightTotal }}%</strong>
          </div>
          <label class="range-field"><span>价格 <b>{{ weights.price }}%</b></span><input v-model.number="weights.price" type="range" min="0" max="100" /></label>
          <label class="range-field"><span>性能 <b>{{ weights.performance }}%</b></span><input v-model.number="weights.performance" type="range" min="0" max="100" /></label>
          <label class="range-field"><span>服务 <b>{{ weights.service }}%</b></span><input v-model.number="weights.service" type="range" min="0" max="100" /></label>
          <label class="field mb-16"><span>调权说明</span><textarea v-model="weights.adjustment_reason" rows="3" placeholder="如偏离 40/40/20 基础权重，请说明原因"></textarea></label>

          <p v-if="error" class="form-error">{{ error }}</p>
          <button class="button primary full" :disabled="busy" @click="runResearch">
            <LoaderCircle v-if="busy" class="spin" :size="16" /><RotateCcw v-else :size="16" />{{ busy ? '正在搜索与分析' : '启动自动市场调研' }}
          </button>
          <div v-if="taskStatus" class="run-status"><StatusBadge :status="taskStatus" /><small>{{ busy ? '正在调用调研工具并汇总来源' : '任务已更新' }}</small></div>
        </section>
      </aside>
    </div>

    <!-- 结果区域 -->
    <section v-if="resultBundle" class="result-section">
      <div class="result-heading">
        <div><span class="eyebrow">智能体输出</span><h2>市场调研结果</h2><p>{{ resultBundle.result.summary }}</p></div>
        <StatusBadge :status="resultBundle.result.status" />
      </div>

      <div class="research-overview">
        <article class="research-status-card">
          <div><small>调研模式</small><strong>{{ researchModeLabel }}</strong></div>
        </article>
        <article><small>搜索调用</small><strong>{{ research.search_queries?.length || 0 }}</strong><span>次</span></article>
        <article><small>可追溯来源</small><strong>{{ sources.length }}</strong><span>条</span></article>
        <article><small>候选产品</small><strong>{{ resultBundle.result.candidate_products?.length || 0 }}</strong><span>个</span></article>
        <article><small>已完成评分</small><strong>{{ resultBundle.result.products.length }}</strong><span>个</span></article>
        <article><small>历史成交</small><strong>{{ historicalTransactions.length }}</strong><span>条</span></article>
      </div>

      <div class="panel">
        <div class="conclusion-box">
          <strong>自动调研结论</strong>
          <p>{{ research.conclusion || '未返回自动调研说明。' }}</p>
          <small v-if="research.page_fetch?.attempted">网页正文已读取 {{ research.page_fetch.readable }} / {{ research.page_fetch.attempted }} 个；其余搜索链接仍需人工核验。</small>
        </div>
        <div v-if="researchWarnings.length" class="research-errors"><span>{{ researchWarnings.join('；') }}</span></div>
      </div>

      <div v-if="knowledge.enabled" class="panel">
        <div class="conclusion-box">
          <strong>知识库补充情况</strong>
          <p v-if="knowledge.chunks">本次引用 {{ knowledge.documents }} 份院内资料、{{ knowledge.chunks }} 个片段：{{ (knowledge.titles || []).join('、') }}</p>
          <p v-else>知识库未命中与本次需求相关的片段。可前往知识库补充产品彩页、注册证或成交公告，再次发起调研。</p>
          <small v-if="knowledgeCoverage.length">已补齐字段：{{ knowledgeCoverage.map((item) => item.label).join('、') }}</small>
          <small v-else-if="knowledge.chunks">命中片段未覆盖注册证、成交价等结构化字段，请补充更具体的资料。</small>
        </div>
        <div v-if="knowledgeCoverage.length" class="tag-list mt-12">
          <span v-for="item in knowledgeCoverage" :key="item.key" class="coverage-chip">{{ item.label }}</span>
        </div>
      </div>

      <div class="panel table-panel">
        <div class="panel-heading"><div><h3>产品调研对比</h3><p>每个候选型号一行；历史成交单价与当前报价分开显示</p></div></div>
        <table>
          <thead>
            <tr><th>品牌</th><th>型号</th><th>当前参考价</th><th>历史成交单价</th><th>核验情况</th><th>待补信息</th></tr>
          </thead>
          <tbody>
            <tr v-for="item in comparisonRows" :key="`${item.vendor_name}-${item.product_name}`">
              <td>{{ item.vendor_name }}</td>
              <td><strong>{{ item.product_name }}</strong></td>
              <td>
                {{ item.current_price_cny ? `¥${Number(item.current_price_cny).toLocaleString()}` : '未核验' }}
                <small v-if="item.price_source || item.price_note" class="cell-sub">
                  {{ priceSourceLabel[item.price_source] || '参考价' }}<template v-if="item.price_note"> · {{ item.price_note }}</template>
                </small>
              </td>
              <td>{{ item.historical_unit_prices?.length ? item.historical_unit_prices.map((record) => `¥${Number(record.amount_cny).toLocaleString()}`).join('、') : '未查到可核验记录' }}</td>
              <td>{{ { met: '已核验', not_met: '不满足条件', unknown: '待核验' }[item.verification_status] || '待核验' }}</td>
              <td>{{ item.review_reason || '无' }}</td>
            </tr>
          </tbody>
        </table>
        <p v-if="!comparisonRows.length" class="inline-empty">尚未识别候选型号，请查看检索来源并补充产品资料。</p>
      </div>

      <div v-if="parameterRows.length" class="panel table-panel parameter-matrix">
        <div class="panel-heading"><div><h3>参数逐项对比</h3><p>每个单元格都要求原文可定位；标记为“—”的参数尚无可核验证据，不能进入排名评分</p></div></div>
        <table>
          <thead>
            <tr>
              <th>参数</th>
              <th v-for="product in candidateProducts" :key="`${product.vendor_name}-${product.product_name}`">
                {{ product.vendor_name }}<small>{{ product.product_name }}</small>
              </th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="row in parameterRows" :key="row.name">
              <td><strong>{{ row.name }}</strong></td>
              <td v-for="(cell, index) in row.cells" :key="index" :title="cell.quote ? `${cell.source}：${cell.quote}` : '未找到可定位原文'">
                <template v-if="cell.status === 'supported'">{{ cell.value }}<small class="fact-source">{{ cell.source }}</small></template>
                <template v-else-if="cell.status === 'uncited'">{{ cell.value }}<small class="fact-source">无可定位原文</small></template>
                <span v-else class="fact-missing">—</span>
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <section v-if="resultBundle.result.products.length" class="panel table-panel">
        <div class="panel-heading"><div><h3>综合评分</h3><p>仅展示已有完整评分依据的产品</p></div></div>
        <table>
          <thead><tr><th>排名</th><th>品牌</th><th>型号</th><th>价格分</th><th>性能分</th><th>服务分</th><th>综合分</th></tr></thead>
          <tbody>
            <tr v-for="item in resultBundle.result.products" :key="`${item.vendor_name}-${item.product_name}`">
              <td>{{ item.rank }}</td><td>{{ item.vendor_name }}</td><td>{{ item.product_name }}</td>
              <td>{{ item.score_breakdown.price }}</td><td>{{ item.performance_score }}</td>
              <td>{{ item.service_score }}</td><td><strong class="score-value">{{ item.total_score }}</strong></td>
            </tr>
          </tbody>
        </table>
      </section>
      <p v-else class="inline-empty">{{ emptyRankingMessage }}</p>

      <div class="result-detail-grid">
        <section class="panel query-panel">
          <div class="panel-heading flex-between"><div><h3>搜索执行记录</h3><p>Agent 实际调用的搜索工具与返回数量</p></div><span class="panel-count">{{ research.search_queries?.length || 0 }}</span></div>
          <div v-if="research.search_queries?.length" class="query-list scroll-area">
            <div v-for="(query, index) in research.search_queries" :key="`${query.tool}-${index}`">
              <span class="query-index">{{ index + 1 }}</span>
              <div class="query-content"><strong>{{ sourceTypeLabel[query.tool?.replace('search_', '')] || query.tool }}</strong><p>{{ query.query }}</p></div>
              <b class="query-count">{{ query.result_count }} 条</b>
            </div>
          </div>
          <p v-else class="inline-empty">未记录搜索调用，可能是自动网络检索已关闭。</p>
        </section>

        <section class="panel source-panel">
          <div class="panel-heading flex-between"><div><h3>网络检索来源</h3><p>搜索链接不等于已核验参数；点击可查看原文</p></div><span class="panel-count">{{ webSources.length }}</span></div>
          <div v-if="webSources.length" class="source-list scroll-area">
            <a v-for="(source, index) in webSources" :key="`${source.url}-${index}`" :href="source.url" target="_blank" rel="noopener noreferrer">
              <span class="source-tag">{{ sourceTypeLabel[source.source_type] || '公开资料' }}</span>
              <div class="source-content">
                <strong>{{ source.title || source.url }}</strong>
                <p>{{ source.snippet || '暂无摘要' }}</p>
                <small v-if="source.page_status === 'readable'">正文已读取</small>
                <small v-else-if="source.page_status === 'unreadable'">网页正文未能读取</small>
                <small class="source-url">{{ source.url }}</small>
              </div>
            </a>
          </div>
          <p v-else class="inline-empty">暂无网络来源。请检查自动检索开关和网络连接。</p>
        </section>
      </div>

      <section v-if="historicalTransactions.length" class="panel table-panel">
        <div class="panel-heading"><div><h3>历史成交记录</h3><p>成交价格和采购单位来自公开公告，使用前请核验原文。</p></div></div>
        <table>
          <thead><tr><th>产品</th><th>采购单位</th><th>成交价格</th><th>公告日期</th><th>来源</th></tr></thead>
          <tbody>
            <tr v-for="(item, index) in historicalTransactions" :key="`${item.source_url}-${index}`">
              <td>{{ item.product_name || '未标明' }}</td>
              <td>{{ item.purchaser || '未标明' }}</td>
              <td>{{ item.transaction_price ? `¥${Number(item.transaction_price).toLocaleString()}` : '未披露' }}</td>
              <td>{{ item.announcement_date || '—' }}</td>
              <td><a class="text-button" :href="item.source_url" target="_blank" rel="noopener noreferrer">查看公告</a></td>
            </tr>
          </tbody>
        </table>
      </section>

      <div v-if="documentSources.length" class="document-evidence-note">另有 {{ documentSources.length }} 条来源来自已上传文件或院内资料检索。</div>

      <div class="panel mt-24">
        <div class="panel-heading"><div><h3>报告下载</h3><p>下载结果后仍需履行院内审核程序</p></div></div>
        <ArtifactDownloads :artifacts="resultBundle.artifacts" />
      </div>
    </section>

    <!-- 恢复调研结果 -->
    <section v-else class="panel mt-24">
      <div class="panel-heading flex-between">
        <div><h3>打开已有调研结果</h3><p>当前浏览器没有这条项目的调研记录，可直接从服务器加载；加载后即可发起人工复核</p></div>
        <button class="button secondary small" :disabled="serverTaskBusy" @click="loadServerTasks"><LoaderCircle v-if="serverTaskBusy" :size="14" class="spin" />刷新</button>
      </div>
      <div v-if="serverTasks.length" class="restore-list">
        <button v-for="task in serverTasks" :key="task.id" class="restore-row" :disabled="restoreBusy" @click="loadTask(task.id)">
          <span class="restore-title">{{ task.title || '未命名需求' }}</span>
          <StatusBadge :status="task.status" />
          <small>{{ new Date(task.created_at).toLocaleString('zh-CN') }}</small>
          <small v-if="task.open_review_items" class="restore-flag">{{ task.open_review_items }} 项待复核</small>
          <code class="restore-id">{{ task.id.slice(0, 8) }}</code>
        </button>
      </div>
      <p v-else class="inline-empty">{{ serverTaskBusy ? '正在读取服务器任务…' : '服务器上没有历史调研任务。' }}</p>
      <p v-if="restoreError" class="form-error">{{ restoreError }}</p>
      <div class="restore-manual">
        <input v-model.trim="manualTaskId" placeholder="或粘贴任务 ID（任务与审计页可复制）" />
        <button class="button secondary small" :disabled="restoreBusy || !manualTaskId" @click="loadTask(manualTaskId)"><LoaderCircle v-if="restoreBusy" :size="14" class="spin" />打开</button>
      </div>
      <p class="inline-empty mt-12">任务列表来自后端服务；若上面提示 404，请重启后端（新版本才有 <code>/api/v1/tasks</code> 列表接口）。</p>
    </section>

    <!-- 人工复核入口 -->
    <section v-if="reviewTaskId" class="panel review-entry mt-24">
      <div class="panel-heading flex-between">
        <div><h3>待人工复核</h3><p>以下事项不会被系统自动判定为最终结论，复核记录会写入审计</p></div>
        <div class="review-entry-actions">
          <span v-if="reviewItems.length" class="review-count">{{ reviewItems.length }} 项待处理</span>
          <button class="button primary small" @click="openReviewPanel">开始人工复核</button>
        </div>
      </div>
      <div class="finding-list">
        <div v-for="item in reviewItems.slice(0, 4)" :key="item.id" class="finding-row">
          <StatusBadge :status="item.severity" :label="item.severity === 'high' ? '高风险' : '待确认'" />
          <div><strong>{{ item.category }}</strong><p>{{ item.message }}</p></div>
        </div>
        <p v-if="reviewItems.length > 4" class="inline-empty">另有 {{ reviewItems.length - 4 }} 项，点击「开始人工复核」查看全部。</p>
        <p v-else-if="!reviewItems.length && !reviewItemsError" class="inline-empty">暂无系统生成的待复核事项，可直接补充资料后提交复核。</p>
        <p v-if="reviewItemsError" class="form-error">复核项加载失败：{{ reviewItemsError }} <button class="link-button" @click="loadReviewItems">重试</button></p>
      </div>
    </section>

    <!-- 复核抽屉 -->
    <div v-if="reviewOpen" class="review-mask" @click.self="closeReviewPanel">
      <aside class="review-drawer">
        <header class="review-drawer-head">
          <div>
            <span class="eyebrow">人工复核</span>
            <h3>补充资料并提交复核</h3>
            <p>提交后会带着你的补充资料和本次结果快照重新执行一次调研，生成新一版结果。</p>
          </div>
          <button class="icon-button" @click="closeReviewPanel"><X :size="18" /></button>
        </header>

        <div class="review-drawer-body">
          <section class="review-section">
            <h4>本次待复核事项 <small>{{ reviewItems.length }} 项</small></h4>
            <div v-if="reviewLoading" class="run-status"><LoaderCircle :size="14" class="spin" /> 正在加载复核项…</div>
            <div v-else-if="!reviewItems.length" class="inline-empty">该任务没有登记复核项，可直接补充资料后提交。</div>
            <div v-for="item in reviewItems" :key="item.id" class="review-item">
              <StatusBadge :status="item.severity" :label="item.severity === 'high' ? '高风险' : '待确认'" />
              <div><strong>{{ item.category }}</strong><p>{{ item.message }}</p></div>
            </div>
          </section>

          <section v-if="reviewItems.length" class="review-section">
            <h4>复核结论</h4>
            <label v-for="option in conclusionOptions" :key="option.value" class="review-option">
              <input v-model="reviewConclusion" type="radio" :value="option.value" /><span>{{ option.label }}</span>
            </label>
            <p class="inline-empty">该结论将同时应用到上面 {{ reviewItems.length }} 项复核事项。</p>
          </section>

          <section class="review-section">
            <h4>补充资料 <small>可选，DOCX / PDF / XLSX / DOC</small></h4>
            <label class="review-upload button secondary small">
              <input type="file" multiple accept=".docx,.doc,.pdf,.xlsx" :disabled="reviewUploadBusy" @change="uploadReviewFiles" />
              <span>{{ reviewUploadBusy ? '正在上传…' : '选择文件上传' }}</span>
            </label>
            <div v-for="(document, index) in reviewDocs" :key="document.id" class="review-doc">
              <span>{{ document.filename }}</span>
              <button class="icon-button danger-icon" @click="removeReviewDoc(index)"><Trash2 :size="14" /></button>
            </div>
          </section>

          <section class="review-section">
            <h4>人工补充取值 <small>可选，会记入复核审计</small></h4>
            <p v-if="!manualGaps.length" class="inline-empty">当前没有待补的必填项。带原文证据的取值优先，人工填写的值以复核人留痕背书。</p>
            <div v-for="entry in manualGaps" :key="entry.key" class="manual-gap">
              <label class="field">
                <span>{{ entry.product.vendor_name }} {{ entry.product.product_name }} · {{ entry.name }}</span>
                <select v-if="entry.boolean && entry.category !== 'service'" v-model="manualInputs[entry.key]">
                  <option value="">未填写</option><option value="是">是（已满足）</option><option value="否">否（不满足）</option>
                </select>
                <select v-else-if="entry.origin" v-model="manualInputs[entry.key]">
                  <option value="">未填写</option><option value="国产">国产</option><option value="进口">进口</option>
                </select>
                <input v-else v-model="manualInputs[entry.key]" :placeholder="entry.category === 'price' ? '填单价，例如 280000（元）' : entry.category === 'service' ? '填具体承诺，如 3 年；填「否」表示不满足' : '填具体取值（如 3 年 / IPX7）'" />
              </label>
              <small v-if="entry.reason">{{ entry.reason }}</small>
            </div>
          </section>

          <section class="review-section">
            <h4>复核记录</h4>
            <label class="field mb-12"><span>复核人</span><input v-model="reviewForm.reviewer" placeholder="姓名或工号" maxlength="120" /></label>
            <label class="field"><span>复核说明（写清判断依据，会进入审计记录）</span><textarea v-model="reviewForm.reason" rows="3" maxlength="4000" placeholder="例如：已补传迈瑞 TE9 说明书第 12 页，图像存储与导出功能见 3.4 节。"></textarea></label>
            <div v-if="reviewHistory.length" class="review-history">
              <p>已提交 {{ reviewHistory.length }} 次复核：</p>
              <div v-for="entry in reviewHistory" :key="entry.id"><span>{{ entry.reviewer }}</span><small>{{ new Date(entry.created_at).toLocaleString('zh-CN') }}</small></div>
            </div>
          </section>

          <p v-if="reviewError" class="form-error">{{ reviewError }}</p>
          <p v-if="reviewNotice" class="review-notice">{{ reviewNotice }}</p>
        </div>

        <footer class="review-drawer-foot">
          <button class="button secondary" :disabled="reviewBusy" @click="closeReviewPanel">取消</button>
          <button class="button primary" :disabled="reviewBusy" @click="submitReview">
            <LoaderCircle v-if="reviewBusy" :size="14" class="spin" />{{ reviewBusy ? '提交中…' : '提交复核并重跑' }}
          </button>
        </footer>
      </aside>
    </div>
  </div>

  <!-- 防白屏兜底 -->
  <EmptyState v-else title="项目不存在或加载失败" description="该项目可能只保存在另一浏览器中，或本地记录已被清除。请返回项目列表重新进入。">
    <button class="button primary small" @click="router.push('/projects')">返回项目列表</button>
  </EmptyState>
</template>

<style scoped>
/* ==============================================
   企业级 SaaS 风格布局 (Scoped 局部样式)
   ============================================== */
.workspace-layout { display: grid; grid-template-columns: 1fr 340px; gap: 24px; align-items: start; margin-top: 24px; }
.workspace-aside .sticky-panel { position: sticky; top: 88px; }
.workspace-primary { display: flex; flex-direction: column; gap: 24px; min-width: 0; }

/* 顶部提示条 */
.notice-bar {
  background: #eff6ff; border: 1px solid #bfdbfe; border-radius: var(--radius-buttons, 8px);
  padding: 12px 16px; display: flex; gap: 12px; font-size: 14px; color: var(--color-corporate-blue, #1e40af); margin-bottom: 24px;
}
.notice-bar strong { white-space: nowrap; }
.notice-bar span { color: var(--text-main, #0f172a); line-height: 1.5; }

/* 表单区块分隔 */
.section-divider { height: 1px; background: var(--border-light, #e5e7eb); margin: 24px 0; }
.mb-12 { margin-bottom: 12px; } .mb-16 { margin-bottom: 16px; } .mt-12 { margin-top: 12px; } .mt-24 { margin-top: 24px; }
.flex-between { display: flex; justify-content: space-between; align-items: flex-start; gap: 16px; }

/* 指标行与表单 */
.indicator-row {
  display: grid; grid-template-columns: 2fr 1fr 1fr 1fr auto 40px; gap: 12px;
  align-items: end; background: var(--color-slate-mist, #f8fafc); border: 1px solid var(--border-light, #e5e7eb);
  padding: 16px; border-radius: var(--radius-cards, 12px); margin-bottom: 12px;
}
.checkbox-field { display: flex; align-items: center; gap: 8px; height: 40px; font-size: 14px; font-weight: 500; color: var(--text-main, #0f172a); cursor: pointer; }
.checkbox-field input[type="checkbox"] { width: 16px; height: 16px; accent-color: var(--color-corporate-blue, #1e40af); cursor: pointer; }

/* 调研范围卡片 */
.research-plan-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 16px; margin-top: 24px; }
.research-plan-grid article { padding: 16px; background: var(--color-slate-mist, #f8fafc); border-radius: var(--radius-buttons, 8px); border: 1px solid var(--border-light, #e5e7eb); }
.research-plan-grid strong { display: block; font-size: 14px; font-weight: 600; color: var(--text-main, #0f172a); margin-bottom: 6px; }
.research-plan-grid small { color: var(--color-slate, #64748b); font-size: 13px; line-height: 1.5; }

/* 上传列表 */
.uploaded-list > div { display: flex; align-items: center; justify-content: space-between; padding: 12px 0; border-bottom: 1px solid var(--border-light, #e5e7eb); }
.uploaded-list strong { display: block; font-size: 14px; color: var(--text-main, #0f172a); }
.uploaded-list small { color: var(--color-slate, #64748b); font-size: 12px; }
.upload-button input[type="file"] { display: none; }

/* 知识库补充 */
.knowledge-strip { display: flex; align-items: center; justify-content: space-between; gap: 16px; margin-top: 20px; padding: 16px; border-radius: var(--radius-cards, 12px); background: var(--surface-white, #ffffff); border: 1px solid var(--border-light, #e5e7eb); }
.knowledge-text strong { display: block; font-size: 14px; color: var(--text-main, #0f172a); }
.knowledge-text small { display: block; color: var(--color-slate, #64748b); font-size: 12px; margin-top: 4px; }
.text-button { font-size: 14px; color: var(--color-corporate-blue, #1e40af); font-weight: 500; text-decoration: none; cursor: pointer; transition: color 150ms; }
.text-button:hover { color: var(--color-corporate-blue-hover, #1d4ed8); }

/* 候选产品 */
.candidate-card { background: var(--color-slate-mist, #f8fafc); border: 1px solid var(--border-light, #e5e7eb); border-radius: var(--radius-cards, 12px); padding: 16px; margin-bottom: 12px; }
.candidate-card header { display: flex; justify-content: space-between; align-items: center; margin-bottom: 16px; font-weight: 600; color: var(--text-main, #0f172a); }

/* 侧边栏权重 */
.range-field { display: flex; flex-direction: column; gap: 8px; margin-bottom: 16px; }
.range-field span { display: flex; justify-content: space-between; font-size: 14px; color: var(--text-main, #0f172a); }
.range-field input[type="range"] { width: 100%; accent-color: var(--color-corporate-blue, #1e40af); }
.weight-total { font-size: 24px; font-weight: 700; color: var(--color-corporate-blue, #1e40af); }
.weight-total.invalid { color: #ef4444; }

/* 结果区概览 */
.result-section { margin-top: 32px; padding-top: 32px; border-top: 1px solid var(--border-light, #e5e7eb); }
.result-heading { display: flex; justify-content: space-between; align-items: flex-start; margin-bottom: 24px; }
.result-heading h2 { font-size: 24px; font-weight: 600; color: var(--text-main, #0f172a); margin: 4px 0 8px; letter-spacing: -0.01em; }
.result-heading p { color: var(--color-slate, #64748b); font-size: 14px; margin: 0; }
.eyebrow { font-size: 12px; color: var(--color-slate, #64748b); font-weight: 600; letter-spacing: 0.04em; text-transform: uppercase; }

.research-overview { display: grid; grid-template-columns: repeat(6, 1fr); gap: 16px; margin-bottom: 24px; }
.research-overview article { background: var(--surface-white, #ffffff); border: 1px solid var(--border-light, #e5e7eb); border-radius: var(--radius-cards, 12px); padding: 16px; display: flex; flex-direction: column; justify-content: center; box-shadow: var(--shadow-sm, 0 1px 2px rgba(15,23,42,0.06)); }
.research-overview .research-status-card { background: #eff6ff; border-color: #bfdbfe; }
.research-overview small { display: block; color: var(--color-slate, #64748b); font-size: 13px; margin-bottom: 4px; }
.research-overview strong { font-size: 24px; font-weight: 700; color: var(--text-main, #0f172a); }
.research-overview span { font-size: 12px; color: var(--color-slate, #64748b); }

.conclusion-box strong { display: block; font-size: 16px; color: var(--text-main, #0f172a); margin-bottom: 8px; }
.conclusion-box p { font-size: 14px; color: var(--text-main, #0f172a); line-height: 1.65; margin: 0 0 8px; }
.conclusion-box small { font-size: 13px; color: var(--color-slate, #64748b); display: block; }
.research-errors { color: #b91c1c; background: #fef2f2; padding: 12px; border-radius: var(--radius-buttons, 8px); font-size: 13px; margin-top: 12px; border: 1px solid #fecaca; }
.coverage-chip { display: inline-block; padding: 4px 10px; border-radius: 6px; background: #eff6ff; color: var(--color-corporate-blue, #1e40af); font-size: 12px; font-weight: 500; border: 1px solid #bfdbfe; }

/* 表格 */
.table-panel { padding: 0; overflow: hidden; }
.table-panel .panel-heading { padding: 24px 24px 16px; margin-bottom: 0; }
.table-panel table { width: 100%; border-collapse: collapse; }
.table-panel th { text-align: left; background: var(--color-slate-mist, #f8fafc); color: var(--color-slate, #64748b); font-size: 13px; font-weight: 500; padding: 12px 24px; border-bottom: 1px solid var(--border-light, #e5e7eb); }
.table-panel th small { display: block; font-weight: 400; color: #94a3b8; margin-top: 2px; }
.table-panel td { font-size: 14px; padding: 16px 24px; border-bottom: 1px solid var(--border-light, #e5e7eb); color: var(--text-main, #0f172a); vertical-align: top; }
.table-panel td strong { font-weight: 600; }
.table-panel tbody tr:hover { background: var(--color-slate-mist, #f8fafc); }
.cell-sub { display: block; font-size: 12px; color: var(--color-slate, #64748b); margin-top: 4px; }
.fact-source { display: block; font-size: 11px; color: #94a3b8; margin-top: 4px; }
.fact-missing { color: #cbd5e1; font-weight: 700; }
.score-value { font-size: 16px; color: var(--color-corporate-blue, #1e40af); font-weight: 700; }

/* 搜索与来源记录双列 */
.result-detail-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 24px; margin: 24px 0; }
.query-panel .panel-heading, .source-panel .panel-heading { padding: 24px; }
.panel-count { font-size: 14px; font-weight: 600; color: var(--color-corporate-blue, #1e40af); background: #eff6ff; padding: 4px 10px; border-radius: var(--radius-badges, 999px); }

.scroll-area { max-height: 320px; overflow-y: auto; padding: 0 24px 24px; scrollbar-width: thin; scrollbar-color: #cbd5e1 transparent; }
.scroll-area::-webkit-scrollbar { width: 6px; } .scroll-area::-webkit-scrollbar-thumb { background: #cbd5e1; border-radius: 3px; }

.query-list > div { display: flex; align-items: flex-start; gap: 12px; padding: 12px 0; border-bottom: 1px solid var(--border-light, #e5e7eb); }
.query-list > div:last-child { border-bottom: none; }
.query-index { width: 24px; height: 24px; border-radius: 50%; background: var(--color-slate-mist, #f8fafc); display: flex; align-items: center; justify-content: center; font-size: 12px; font-weight: 600; color: var(--color-slate, #64748b); flex-shrink: 0; margin-top: 2px; }
.query-content { flex: 1; } .query-content strong { display: block; font-size: 14px; color: var(--text-main, #0f172a); } .query-content p { margin: 4px 0 0; font-size: 13px; color: var(--color-slate, #64748b); line-height: 1.5; }
.query-count { font-size: 13px; color: var(--color-slate, #64748b); font-weight: 500; white-space: nowrap; margin-top: 2px; }

.source-list a { display: flex; align-items: flex-start; gap: 12px; padding: 12px; border-radius: var(--radius-buttons, 8px); border: 1px solid transparent; transition: all 150ms; text-decoration: none; border-bottom: 1px solid var(--border-light, #e5e7eb); }
.source-list a:hover { background: var(--color-slate-mist, #f8fafc); border-color: var(--border-light, #e5e7eb); }
.source-list a:last-child { border-bottom: none; }
.source-tag { background: #eff6ff; color: var(--color-corporate-blue, #1e40af); font-size: 11px; padding: 2px 6px; border-radius: 4px; white-space: nowrap; }
.source-content strong { display: block; font-size: 14px; color: var(--text-main, #0f172a); line-height: 1.4; }
.source-content p { margin: 4px 0; font-size: 12px; color: var(--color-slate, #64748b); line-height: 1.5; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden; }
.source-content small { font-size: 11px; color: #94a3b8; }
.source-url { display: block; margin-top: 6px; word-break: break-all; color: #94a3b8; }

.document-evidence-note { color: var(--color-slate, #64748b); font-size: 13px; margin: 16px 0; }

/* 恢复列表 */
.restore-list { display: flex; flex-direction: column; gap: 8px; padding: 0 24px 16px; }
.restore-row { display: grid; grid-template-columns: minmax(0,1fr) auto auto auto auto; align-items: center; gap: 12px; padding: 12px; border: 1px solid var(--border-light, #e5e7eb); border-radius: var(--radius-buttons, 8px); background: var(--surface-white, #ffffff); cursor: pointer; text-align: left; font-size: 14px; color: var(--text-main, #0f172a); transition: all 150ms; }
.restore-row:hover { border-color: var(--color-action-blue, #3b82f6); box-shadow: var(--shadow-sm); }
.restore-row:disabled { opacity: 0.5; cursor: default; }
.restore-title { font-weight: 600; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.restore-row small { color: var(--color-slate, #64748b); font-size: 13px; white-space: nowrap; }
.restore-flag { color: #d97706; background: #fef3c7; padding: 2px 8px; border-radius: 6px; }
.restore-id { font-family: monospace; color: #94a3b8; font-size: 12px; }
.restore-manual { display: flex; gap: 12px; padding: 0 24px; }
.restore-manual input { flex: 1; padding: 8px 12px; border: 1px solid #d1d5db; border-radius: var(--radius-inputs, 8px); font-size: 14px; outline: none; }
.restore-manual input:focus { border-color: var(--color-corporate-blue, #1e40af); box-shadow: var(--focus-ring); }

/* 待复核 */
.review-entry { border-color: #bfdbfe; }
.review-entry-actions { display: flex; align-items: center; gap: 12px; }
.review-count { font-size: 13px; color: #d97706; background: #fef3c7; padding: 4px 10px; border-radius: var(--radius-badges, 999px); font-weight: 500; }
.finding-list { padding: 0 24px 24px; }
.finding-row { display: flex; gap: 16px; padding: 16px 0; border-bottom: 1px solid var(--border-light, #e5e7eb); }
.finding-row:last-child { border-bottom: none; }
.finding-row strong { display: block; font-size: 14px; color: var(--text-main, #0f172a); margin-bottom: 4px; }
.finding-row p { margin: 0; color: var(--color-slate, #64748b); font-size: 13px; line-height: 1.5; }

/* 复核抽屉 */
.review-mask { position: fixed; inset: 0; background: rgba(15, 23, 42, 0.5); backdrop-filter: blur(2px); display: flex; justify-content: flex-end; z-index: 100; }
.review-drawer { width: min(560px, 100%); height: 100%; background: var(--surface-white, #ffffff); display: flex; flex-direction: column; box-shadow: -4px 0 24px rgba(15, 23, 42, 0.1); }
.review-drawer-head { display: flex; justify-content: space-between; align-items: flex-start; padding: 24px; border-bottom: 1px solid var(--border-light, #e5e7eb); }
.review-drawer-head h3 { margin: 4px 0 8px; font-size: 20px; font-weight: 600; color: var(--text-main, #0f172a); }
.review-drawer-head p { margin: 0; font-size: 13px; color: var(--color-slate, #64748b); line-height: 1.5; }
.review-drawer-body { flex: 1; overflow-y: auto; padding: 24px; background: var(--color-slate-mist, #f8fafc); }
.review-drawer-foot { display: flex; justify-content: flex-end; gap: 12px; padding: 16px 24px; border-top: 1px solid var(--border-light, #e5e7eb); background: var(--surface-white, #ffffff); }

.review-section { margin-bottom: 24px; background: var(--surface-white, #ffffff); padding: 20px; border-radius: var(--radius-cards, 12px); border: 1px solid var(--border-light, #e5e7eb); box-shadow: var(--shadow-sm); }
.review-section h4 { margin: 0 0 16px; font-size: 15px; font-weight: 600; color: var(--text-main, #0f172a); }
.review-section h4 small { color: var(--color-slate, #64748b); font-weight: 400; margin-left: 8px; }
.review-item { display: flex; gap: 12px; padding: 12px 0; border-bottom: 1px solid var(--border-light, #e5e7eb); }
.review-item:last-child { border-bottom: none; }
.review-item strong { display: block; font-size: 14px; color: var(--text-main, #0f172a); margin-bottom: 4px; }
.review-item p { margin: 0; font-size: 13px; color: var(--color-slate, #64748b); line-height: 1.5; }

.review-option { display: flex; align-items: center; gap: 8px; font-size: 14px; color: var(--text-main, #0f172a); padding: 8px 0; cursor: pointer; }
.review-option input[type="radio"] { accent-color: var(--color-corporate-blue, #1e40af); width: 16px; height: 16px; }

.manual-gap { padding: 12px 0; border-bottom: 1px dashed var(--border-light, #e5e7eb); }
.manual-gap:last-child { border-bottom: none; }
.manual-gap small { display: block; margin-top: 6px; font-size: 12px; color: var(--color-slate, #64748b); }

.review-upload { display: inline-flex; cursor: pointer; margin-bottom: 12px; }
.review-upload input[type="file"] { display: none; }
.review-doc { display: flex; align-items: center; justify-content: space-between; padding: 8px 12px; background: var(--color-slate-mist, #f8fafc); border: 1px solid var(--border-light, #e5e7eb); border-radius: var(--radius-buttons, 8px); font-size: 13px; margin-bottom: 8px; }

.review-history p { margin: 0 0 8px; font-size: 13px; color: var(--color-slate, #64748b); }
.review-history > div { display: flex; justify-content: space-between; font-size: 13px; color: var(--text-main, #0f172a); padding: 6px 0; border-bottom: 1px solid var(--border-light, #e5e7eb); }
.review-history > div:last-child { border-bottom: none; }
.review-notice { color: #15803d; background: #f0fdf4; border: 1px solid #bbf7d0; padding: 12px; border-radius: var(--radius-buttons, 8px); font-size: 13px; }

/* 加载动画 */
.spin { animation: spin 1s linear infinite; }
@keyframes spin { from { transform: rotate(0deg); } to { transform: rotate(360deg); } }

/* 响应式调整 */
@media (max-width: 1100px) {
  .workspace-layout { grid-template-columns: 1fr; }
  .workspace-aside .sticky-panel { position: static; }
  .research-overview { grid-template-columns: repeat(3, 1fr); }
  .result-detail-grid { grid-template-columns: 1fr; }
}
@media (max-width: 768px) {
  .research-overview { grid-template-columns: repeat(2, 1fr); }
  .form-grid { grid-template-columns: 1fr; }
  .form-grid .span-2 { grid-column: span 1; }
  .indicator-row { grid-template-columns: 1fr; }
  .research-plan-grid { grid-template-columns: 1fr; }
  .knowledge-strip { flex-direction: column; align-items: flex-start; }
  .restore-row { grid-template-columns: 1fr; gap: 8px; }
}
</style>