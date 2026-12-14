<script setup>
import { computed } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ArrowRight, Building2, CalendarDays, CircleCheck, CircleDot, ClipboardList, FileSearch, Scale, WalletCards } from '@lucide/vue'
import PageHeader from '../components/PageHeader.vue'
import EmptyState from '../components/EmptyState.vue'
import StatusBadge from '../components/StatusBadge.vue'
import { getProject } from '../state/workspace'
import { formatDate, formatMoney } from '../utils/format'

const route = useRoute(); const router = useRouter()
const project = computed(() => getProject(route.params.id))
const stages = computed(() => project.value ? [
  { key: 'requirement', title: '需求确认', desc: '采购需求与关键指标', done: true },
  { key: 'market_research', title: '市场调研', desc: '产品对比、评分与来源佐证', to: `/projects/${project.value.id}/market`, done: !!project.value.tasks.market_research },
  { key: 'tender_generation', title: '招标文件编制', desc: '共性参数与章节草案', to: `/projects/${project.value.id}/tender`, done: !!project.value.tasks.tender_generation },
  { key: 'compliance_review', title: '合规检测', desc: '风险分级与修改建议', to: `/projects/${project.value.id}/review`, done: !!project.value.tasks.compliance_review },
] : [])
</script>

<template>
  <div v-if="project">
    <PageHeader eyebrow="采购项目详情" :title="project.title" description="所有智能体结果均需经业务、采购或法务人员确认后使用。">
      <button class="button primary" @click="router.push(`/projects/${project.id}/market`)">继续项目 <ArrowRight :size="16" /></button>
    </PageHeader>

    <!-- 元数据栏 -->
    <div class="meta-bar">
      <div v-for="(item, i) in [{icon: Building2, label: '申请科室', val: project.department || '未指定'}, {icon: WalletCards, label: '预算上限', val: formatMoney(project.budgetMax)}, {icon: ClipboardList, label: '采购类型', val: project.category}, {icon: CalendarDays, label: '最近更新', val: formatDate(project.updatedAt)}]" :key="i">
        <component :is="item.icon" :size="18" />
        <div><span>{{ item.label }}</span><strong>{{ item.val }}</strong></div>
      </div>
    </div>

    <!-- 项目流程 -->
    <section class="panel">
      <div class="panel-heading"><div><h3>项目流程</h3><p>按顺序完成三类智能体任务，确保输入和证据连续传递。</p></div></div>
      <div class="stage-grid">
        <button v-for="(item, index) in stages" :key="item.key" :class="['stage-card', { done: item.done }]" :disabled="!item.to" @click="item.to && router.push(item.to)">
          <component :is="item.done ? CircleCheck : CircleDot" :size="20" class="stage-icon" />
          <div class="stage-text"><small>阶段 {{ index+1 }}</small><strong>{{ item.title }}</strong><p>{{ item.desc }}</p></div>
          <ArrowRight v-if="item.to" :size="16" class="stage-arrow" />
        </button>
      </div>
    </section>

    <!-- 底部双列 -->
    <section class="two-cols">
      <div class="panel">
        <div class="panel-heading"><div><h3>采购需求概览</h3><p>当前项目的结构化输入</p></div></div>
        <div class="req-block"><h4>功能诉求</h4><ul v-if="project.functions?.length"><li v-for="item in project.functions" :key="item">{{ item }}</li></ul><p v-else class="muted">未填写</p></div>
        <div class="req-block"><h4>关键指标</h4><div class="tag-list"><span v-for="item in project.indicators" :key="item.name" class="requirement-tag">{{ item.name }} {{ item.operator }} {{ item.target }}{{ item.unit }} <b>{{ item.required ? '必达' : '加分' }}</b></span><span v-if="!project.indicators?.length" class="muted">未设置</span></div></div>
        <div class="req-block"><h4>服务要求</h4><ul v-if="project.serviceRequirements?.length"><li v-for="item in project.serviceRequirements" :key="item">{{ item }}</li></ul><p v-else class="muted">未填写</p></div>
      </div>

      <div class="panel">
        <div class="panel-heading"><div><h3>任务状态</h3><p>项目关联的真实后端任务</p></div></div>
        <div class="task-list">
          <div v-for="stage in stages.slice(1)" :key="stage.key">
            <span class="task-icon"><component :is="stage.key === 'market_research' ? FileSearch : Scale" :size="16" /></span>
            <div class="task-text"><strong>{{ stage.title }}</strong><small>{{ stage.done ? '已有可用结果' : '尚未执行' }}</small></div>
            <StatusBadge :status="stage.done ? 'completed' : 'pending'" />
          </div>
        </div>
      </div>
    </section>
  </div>
  <EmptyState v-else title="项目不存在" description="该项目可能已被清除。"><button class="button primary small" @click="router.push('/projects')">返回项目列表</button></EmptyState>
</template>

<style scoped>
/* 仅做布局，样式（圆角/边框/背景）全部复用 src/style 全局定义 */
.meta-bar { display: grid; grid-template-columns: repeat(4, 1fr); gap: 20px; padding: 20px; margin-bottom: 24px; }
.meta-bar > div { display: flex; align-items: center; gap: 12px; color: var(--color-slate); }
.meta-bar span { display: block; font-size: 12px; margin-bottom: 2px; }
.meta-bar strong { font-size: 14px; color: var(--text-main); font-weight: 600; }

.stage-grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 16px; margin-top: 16px; }
.stage-card { display: flex; align-items: flex-start; gap: 12px; padding: 16px; text-align: left; cursor: pointer; background: var(--surface-white); border: 1px solid var(--border-light); border-radius: var(--radius-cards); transition: all 0.15s; }
.stage-card:hover:not(:disabled) { transform: translateY(-2px); box-shadow: var(--shadow-md); border-color: var(--color-action-blue); }
.stage-card.done, .stage-card:disabled { background: var(--color-slate-mist); cursor: default; box-shadow: none; }
.stage-icon { color: var(--color-corporate-blue); flex-shrink: 0; margin-top: 2px; }
.stage-card.done .stage-icon { color: var(--color-confirm-green); }
.stage-text small { font-size: 12px; color: var(--color-slate); }
.stage-text strong { display: block; font-size: 14px; margin: 2px 0 4px; color: var(--text-main); }
.stage-text p { font-size: 12px; color: var(--color-slate); margin: 0; line-height: 1.5; }
.stage-arrow { color: var(--color-slate); align-self: center; margin-left: auto; }

.two-cols { display: grid; grid-template-columns: 2fr 1fr; gap: 24px; }
.req-block { border-top: 1px solid var(--border-light); padding: 16px 0; }
.req-block h4 { font-size: 14px; margin: 0 0 10px; }
.req-block ul { margin: 0; padding-left: 20px; font-size: 14px; line-height: 1.65; }
.requirement-tag { background: #eff6ff; color: var(--color-corporate-blue); padding: 4px 10px; border-radius: 6px; font-size: 13px; }
.requirement-tag b { color: var(--color-slate); font-size: 11px; font-weight: normal; margin-left: 4px; }

.task-list > div { display: flex; align-items: center; gap: 12px; padding: 16px 0; border-top: 1px solid var(--border-light); }
.task-icon { width: 36px; height: 36px; border-radius: 8px; background: var(--color-slate-mist); display: flex; align-items: center; justify-content: center; color: var(--color-slate); flex-shrink: 0; }
.task-text { flex: 1; }
.task-text strong { display: block; font-size: 14px; }
.task-text small { font-size: 12px; color: var(--color-slate); }
.muted { font-size: 13px; color: var(--color-slate); margin: 0; }
</style>