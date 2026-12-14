<script setup>
import { reactive, ref } from 'vue'
import { useRouter } from 'vue-router'
import { ArrowLeft, ArrowRight, Check, Plus, Trash2 } from '@lucide/vue'
import PageHeader from '../components/PageHeader.vue'
import { addProject } from '../state/workspace'

const router = useRouter()
const step = ref(1)
const form = reactive({ title: '', department: '', owner: '', category: '医疗设备', budgetMin: null, budgetMax: null, functionsText: '', serviceText: '', indicators: [{ name: '', operator: '>=', target: '', unit: '', required: true }] })
const error = ref('')
function next() { if (!form.title.trim()) { error.value = '请填写采购项目名称'; return } error.value = ''; step.value += 1 }
function addIndicator() { form.indicators.push({ name: '', operator: '>=', target: '', unit: '', required: true }) }
function submit() {
  const project = addProject({ ...form, functions: form.functionsText.split('\n').map(v => v.trim()).filter(Boolean), serviceRequirements: form.serviceText.split('\n').map(v => v.trim()).filter(Boolean), indicators: form.indicators.filter(v => v.name && v.target !== '') })
  router.push(`/projects/${project.id}`)
}
</script>

<template>
  <div class="narrow-page">
    <PageHeader eyebrow="采购项目" title="新建采购项目" description="先建立项目档案，再进入市场调研与文件编制流程。">
      <button class="button secondary" @click="router.push('/projects')"><ArrowLeft :size="16" /> 返回列表</button>
    </PageHeader>

    <!-- 修复后的横向步骤条 -->
    <div class="stepper">
      <div v-for="item in 3" :key="item" :class="['step', { active: step >= item, current: step === item }]">
        <span class="step-icon">
          <Check v-if="step > item" :size="14" />
          <template v-else>{{ item }}</template>
        </span>
        <div class="step-text">
          <strong>{{ ['基本信息', '采购需求', '确认创建'][item-1] }}</strong>
          <small>{{ ['确定项目归属', '录入指标与服务要求', '核对项目内容'][item-1] }}</small>
        </div>
      </div>
    </div>

    <form class="form-card" @submit.prevent="submit">
      <!-- 步骤 1 -->
      <template v-if="step === 1">
        <div class="form-section-title">
          <span>01</span>
          <div>
            <h3>项目基本信息</h3>
            <p>用于建立院内采购项目档案。</p>
          </div>
        </div>
        <div class="form-grid">
          <label class="field span-2">
            <span>项目名称 <b>*</b></span>
            <input v-model="form.title" placeholder="例如：检验科全自动生化分析仪采购" />
          </label>
          <label class="field">
            <span>申请科室</span>
            <input v-model="form.department" placeholder="例如：检验科" />
          </label>
          <label class="field">
            <span>项目负责人</span>
            <input v-model="form.owner" placeholder="姓名" />
          </label>
          <label class="field">
            <span>采购类型</span>
            <select v-model="form.category">
              <option>医疗设备</option><option>医用耗材</option><option>信息化服务</option><option>工程项目</option><option>其他服务</option>
            </select>
          </label>
          <div class="field"></div> <!-- 占位保持网格对齐 -->
          <label class="field">
            <span>预算下限（元）</span>
            <input v-model.number="form.budgetMin" type="number" min="0" placeholder="0.00" />
          </label>
          <label class="field">
            <span>预算上限（元）</span>
            <input v-model.number="form.budgetMax" type="number" min="0" placeholder="0.00" />
          </label>
        </div>
        <p v-if="error" class="form-error">{{ error }}</p>
        <div class="form-actions">
          <button type="button" class="button primary" @click="next">下一步 <ArrowRight :size="16" /></button>
        </div>
      </template>

      <!-- 步骤 2 -->
      <template v-else-if="step === 2">
        <div class="form-section-title">
          <span>02</span>
          <div>
            <h3>采购需求</h3>
            <p>结构化需求会直接传给市场调研智能体。</p>
          </div>
        </div>
        <div class="form-grid">
          <label class="field span-2">
            <span>功能诉求</span>
            <textarea v-model="form.functionsText" rows="4" placeholder="每行填写一项，例如：&#10;支持急诊样本优先检测&#10;具备自动复检能力"></textarea>
          </label>
          <label class="field span-2">
            <span>服务与维保要求</span>
            <textarea v-model="form.serviceText" rows="3" placeholder="每行填写一项，例如：三年整机质保"></textarea>
          </label>
        </div>

        <div class="subsection-heading">
          <div>
            <h4>关键指标</h4>
            <p>区分必达项与加分项，避免无依据的排他参数。</p>
          </div>
          <button type="button" class="button secondary small" @click="addIndicator"><Plus :size="14" /> 添加指标</button>
        </div>

        <div class="indicator-list">
          <div v-for="(item, index) in form.indicators" :key="index" class="indicator-row">
            <input v-model="item.name" placeholder="指标名称" />
            <select v-model="item.operator">
              <option>&gt;=</option><option>&lt;=</option><option>=</option><option>contains</option>
            </select>
            <input v-model="item.target" placeholder="目标值" />
            <input v-model="item.unit" placeholder="单位" />
            <label class="check-field">
              <input v-model="item.required" type="checkbox" /> 必达
            </label>
            <button type="button" class="icon-button danger-icon" :disabled="form.indicators.length === 1" @click="form.indicators.splice(index,1)">
              <Trash2 :size="16" />
            </button>
          </div>
        </div>

        <div class="form-actions split">
          <button type="button" class="button ghost" @click="step--"><ArrowLeft :size="16" /> 上一步</button>
          <button type="button" class="button primary" @click="step++">核对信息 <ArrowRight :size="16" /></button>
        </div>
      </template>

      <!-- 步骤 3 -->
      <template v-else>
        <div class="form-section-title">
          <span>03</span>
          <div>
            <h3>确认创建</h3>
            <p>项目创建后仍可在市场调研页面调整指标和候选产品。</p>
          </div>
        </div>

        <div class="review-summary">
          <div><small>项目名称</small><strong>{{ form.title }}</strong></div>
          <div><small>申请科室</small><strong>{{ form.department || '未填写' }}</strong></div>
          <div><small>采购类型</small><strong>{{ form.category }}</strong></div>
          <div><small>关键指标</small><strong>{{ form.indicators.filter(v => v.name).length }} 项</strong></div>
          <div class="span-2">
            <small>重要说明</small>
            <p>智能体输出仅作为采购立项、文件编制和合规审查的辅助材料，不替代采购委员会、法务或采购管理部门的最终判断。</p>
          </div>
        </div>

        <div class="form-actions split">
          <button type="button" class="button ghost" @click="step--"><ArrowLeft :size="16" /> 上一步</button>
          <button type="submit" class="button primary"><Check :size="16" /> 创建并进入项目</button>
        </div>
      </template>
    </form>
  </div>
</template>

<style scoped>
/* ==============================================
   页面布局与头部
   ============================================== */
.narrow-page {
  max-width: 900px; /* 收缩页面宽度，让表单更聚焦，符合规范单栏/双栏限制 */
  margin: 0 auto;
}

/* 覆盖 PageHeader 组件可能带来的过大标题 */
:deep(.page-header h1),
:deep(.page-header h2) {
  font-size: 28px;
  font-weight: 600;
  letter-spacing: -0.01em;
  color: var(--text-main);
  margin: 0 0 6px 0;
}
:deep(.page-header p) {
  color: var(--color-slate);
  font-size: 14px;
}

/* ==============================================
   步骤条 Stepper（横向排列，企业风质感）
   ============================================== */
.stepper {
  display: flex;
  align-items: center;
  gap: 40px;
  background: var(--surface-white);
  border: 1px solid var(--border-light);
  border-radius: var(--radius-cards);
  padding: 20px 32px;
  margin-bottom: 24px;
  box-shadow: var(--shadow-sm);
  position: relative;
}

.step {
  display: flex;
  align-items: center;
  gap: 12px;
  position: relative;
  z-index: 1;
}

/* 连接线 */
.step:not(:last-child)::after {
  content: "";
  position: absolute;
  top: 50%;
  left: 100%;
  width: 40px;
  height: 1px;
  background-color: var(--border-light);
  transform: translateY(-50%);
  z-index: -1;
}

.step-icon {
  width: 32px;
  height: 32px;
  border-radius: 50%;
  background: var(--color-slate-mist);
  border: 1px solid var(--border-light);
  color: var(--color-slate);
  display: grid;
  place-items: center;
  font-size: 14px;
  font-weight: 600;
  transition: all var(--transition-fast);
}

.step.active .step-icon {
  background: var(--color-corporate-blue);
  border-color: var(--color-corporate-blue);
  color: #ffffff;
}

.step-text {
  display: flex;
  flex-direction: column;
}

.step-text strong {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-slate);
  transition: color var(--transition-fast);
}

.step.active .step-text strong {
  color: var(--text-main);
}

.step-text small {
  font-size: 12px;
  color: var(--color-slate);
  margin-top: 2px;
}

/* ==============================================
   表单卡片与网格
   ============================================== */
.form-card {
  background: var(--surface-white);
  border: 1px solid var(--border-light);
  border-radius: var(--radius-cards);
  padding: 32px;
  box-shadow: var(--shadow-sm);
}

.form-section-title {
  display: flex;
  align-items: flex-start;
  gap: 16px;
  margin-bottom: 28px;
  padding-bottom: 20px;
  border-bottom: 1px solid var(--border-light);
}

.form-section-title > span {
  width: 36px;
  height: 36px;
  border-radius: 8px;
  background: #eff6ff;
  color: var(--color-corporate-blue);
  display: grid;
  place-items: center;
  font-weight: 700;
  font-size: 15px;
  flex: none;
}

.form-section-title h3 {
  font-size: 18px;
  margin: 0;
  font-weight: 600;
  color: var(--text-main);
}

.form-section-title p {
  font-size: 13px;
  color: var(--color-slate);
  margin: 4px 0 0;
}

.form-grid {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 20px 24px;
}

.span-2 {
  grid-column: span 2;
}

/* 表单字段 */
.field {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.field > span {
  font-size: 13px;
  font-weight: 500;
  color: var(--text-main);
}

.field > span b {
  color: #ef4444; /* 必填项红星 */
}

.field input,
.field select,
.field textarea {
  width: 100%;
  border: 1px solid var(--border-light);
  border-radius: var(--radius-inputs);
  background: var(--surface-white);
  color: var(--text-main);
  outline: none;
  padding: 0 12px;
  font-size: 14px;
  transition: all var(--transition-fast);
}

.field input,
.field select {
  height: 40px;
}

.field textarea {
  padding: 12px;
  line-height: 1.65;
  resize: vertical;
}

.field input:focus,
.field select:focus,
.field textarea:focus {
  border-color: var(--color-corporate-blue);
  box-shadow: var(--focus-ring);
}

/* ==============================================
   指标列表
   ============================================== */
.subsection-heading {
  display: flex;
  justify-content: space-between;
  align-items: flex-end;
  margin-top: 32px;
  margin-bottom: 16px;
}

.subsection-heading h4 {
  font-size: 16px;
  margin: 0;
  font-weight: 600;
  color: var(--text-main);
}

.subsection-heading p {
  font-size: 13px;
  color: var(--color-slate);
  margin: 4px 0 0;
}

.indicator-list {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.indicator-row {
  display: grid;
  grid-template-columns: 2fr 80px 1fr 80px 80px 36px;
  gap: 12px;
  align-items: center;
  background: var(--color-slate-mist);
  border: 1px solid var(--border-light);
  border-radius: var(--radius-buttons);
  padding: 12px;
  transition: border-color var(--transition-fast);
}

.indicator-row:focus-within {
  border-color: var(--color-action-blue);
  background: var(--surface-white);
}

.indicator-row input,
.indicator-row select {
  width: 100%;
  height: 36px;
  border: 1px solid var(--border-light);
  border-radius: 6px;
  padding: 0 10px;
  font-size: 13px;
  outline: none;
  background: var(--surface-white);
}

.indicator-row input:focus,
.indicator-row select:focus {
  border-color: var(--color-corporate-blue);
}

.check-field {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  font-size: 13px;
  color: var(--text-main);
  cursor: pointer;
}

.danger-icon {
  color: var(--color-slate);
}

.danger-icon:hover:not(:disabled) {
  color: #ef4444;
  background: #fef2f2;
  border-color: #fecaca;
}

/* ==============================================
   复核与操作按钮区
   ============================================== */
.review-summary {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 16px;
  background: var(--color-slate-mist);
  border-radius: var(--radius-cards);
  padding: 24px;
  margin-bottom: 24px;
}

.review-summary > div {
  background: var(--surface-white);
  border: 1px solid var(--border-light);
  border-radius: var(--radius-buttons);
  padding: 16px;
}

.review-summary small {
  display: block;
  font-size: 12px;
  color: var(--color-slate);
  margin-bottom: 6px;
}

.review-summary strong {
  font-size: 15px;
  color: var(--text-main);
  font-weight: 600;
}

.review-summary .span-2 {
  grid-column: span 2;
}

.review-summary p {
  font-size: 13px;
  line-height: 1.65;
  color: var(--text-main);
  margin: 0;
}

/* 底部按钮与报错 */
.form-error {
  font-size: 13px;
  color: #b91c1c;
  background: #fef2f2;
  border: 1px solid #fecaca;
  border-radius: var(--radius-buttons);
  padding: 12px 16px;
  margin-top: 20px;
}

.form-actions {
  display: flex;
  justify-content: flex-end;
  margin-top: 32px;
  padding-top: 24px;
  border-top: 1px solid var(--border-light);
}

.form-actions.split {
  justify-content: space-between;
}
</style>