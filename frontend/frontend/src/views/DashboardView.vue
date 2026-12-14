<script setup>
import { computed } from 'vue'
import { useRouter } from 'vue-router'
import { ArrowRight, CircleAlert, FileCheck2, FolderKanban, Plus, ScanSearch } from '@lucide/vue'
import PageHeader from '../components/PageHeader.vue'
import EmptyState from '../components/EmptyState.vue'
import StatusBadge from '../components/StatusBadge.vue'
import { workspace } from '../state/workspace'
import { formatDate, taskTypeLabel } from '../utils/format'

const router = useRouter()
const activeProjects = computed(() => workspace.projects.slice(0, 5))
const completedTasks = computed(() => workspace.tasks.filter((item) => item.status === 'completed').length)
const riskTasks = computed(() => workspace.tasks.filter((item) => item.status === 'needs_review').length)
</script>

<template>
  <div class="dashboard-container">
    <PageHeader
      eyebrow="采购工作总览"
      title="上午好，采购管理员"
      description="所有智能体输出结论均需人工复核。"
    >
      <button class="button primary" @click="router.push('/projects/new')">
        <Plus :size="16" /> 新建采购项目
      </button>
    </PageHeader>

    <!-- 指标卡片区域 -->
    <section class="metric-grid">
      <article class="metric-card">
        <span class="metric-icon blue"><FolderKanban :size="20" /></span>
        <div class="metric-content">
          <small>采购项目</small>
          <strong>{{ workspace.projects.length }}</strong>
        </div>
      </article>
      <article class="metric-card">
        <span class="metric-icon green"><FileCheck2 :size="20" /></span>
        <div class="metric-content">
          <small>已完成任务</small>
          <strong>{{ completedTasks }}</strong>
        </div>
      </article>
      <article class="metric-card">
        <span class="metric-icon amber"><CircleAlert :size="20" /></span>
        <div class="metric-content">
          <small>待人工复核</small>
          <strong>{{ riskTasks }}</strong>
        </div>
      </article>
      <article class="metric-card">
        <span class="metric-icon violet"><ScanSearch :size="20" /></span>
        <div class="metric-content">
          <small>已解析资料</small>
          <strong>{{ workspace.documents.length }}</strong>
        </div>
      </article>
    </section>

    <!-- 主内容双栏 -->
    <section class="content-grid">
      <div class="panel">
        <div class="panel-heading">
          <h3>最近项目</h3>
          <button class="text-btn" @click="router.push('/projects')">
            查看全部 <ArrowRight :size="15" />
          </button>
        </div>
        <div v-if="activeProjects.length" class="project-list">
          <button
            v-for="project in activeProjects"
            :key="project.id"
            class="project-row"
            @click="router.push(`/projects/${project.id}`)"
          >
            <span class="project-avatar">{{ project.title.slice(0, 1) }}</span>
            <div class="project-info">
              <strong>{{ project.title }}</strong>
              <small>{{ project.department || '未指定科室' }}</small>
            </div>
            <StatusBadge
              :status="project.stage === 'review' ? 'needs_review' : 'running'"
              :label="project.stage === 'review' ? '合规复核' : '进行中'"
            />
            <time>{{ formatDate(project.updatedAt) }}</time>
            <ArrowRight :size="16" class="row-arrow" />
          </button>
        </div>
        <EmptyState v-else title="暂无采购项目" description="点击上方按钮创建新项目">
          <button class="button primary small" @click="router.push('/projects/new')">新建项目</button>
        </EmptyState>
      </div>

      <div class="panel">
        <div class="panel-heading">
          <h3>最近任务</h3>
        </div>
        <div v-if="workspace.tasks.length" class="compact-list">
          <div v-for="task in workspace.tasks.slice(0, 5)" :key="task.id" class="compact-row">
            <span class="mini-dot"></span>
            <div class="task-info">
              <strong>{{ taskTypeLabel[task.task_type] }}</strong>
              <small>{{ formatDate(task.updated_at || task.savedAt) }}</small>
            </div>
            <StatusBadge :status="task.status" />
          </div>
        </div>
        <EmptyState v-else title="暂无智能体任务" description="执行任务后记录将展示于此" />
      </div>
    </section>
  </div>
</template>

<style scoped>
/* ==============================================
   页面布局容器 (交由全局背景色接管)
   ============================================== */
.dashboard-container {
  padding: 32px;
  max-width: 1200px;
  margin: 0 auto;
}

/* ==============================================
   指标卡片网格
   ============================================== */
.metric-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 24px;
  margin: 24px 0;
}

.metric-card {
  background: var(--surface-white, #ffffff);
  border: 1px solid var(--border-light, #e5e7eb);
  border-radius: var(--radius-cards, 12px);
  padding: 24px;
  box-shadow: var(--shadow-sm, 0 1px 2px rgba(15, 23, 42, 0.06));
  display: flex;
  align-items: center;
  gap: 16px;
  transition: transform var(--transition-fast, 150ms), box-shadow var(--transition-fast, 150ms);
}

.metric-card:hover {
  transform: translateY(-2px);
  box-shadow: var(--shadow-md, 0 4px 12px rgba(15, 23, 42, 0.08));
}

.metric-icon {
  width: 40px;
  height: 40px;
  border-radius: 10px;
  display: grid;
  place-items: center;
  flex-shrink: 0;
}

/* 统一使用极浅底色配深色图标 */
.metric-icon.blue { background: #eff6ff; color: var(--color-corporate-blue, #1e40af); }
.metric-icon.green { background: #f0fdf4; color: var(--color-confirm-green, #10b981); }
.metric-icon.amber { background: #fffbeb; color: #d97706; }
.metric-icon.violet { background: #f5f3ff; color: #7c3aed; }

.metric-content small {
  display: block;
  font-size: 14px;
  color: var(--color-slate, #64748b);
  margin-bottom: 6px;
  font-weight: 500;
}

.metric-content strong {
  font-size: 28px;
  font-weight: 700;
  color: var(--text-main, #0f172a);
  line-height: 1;
  letter-spacing: -0.02em;
}

/* ==============================================
   双栏面板
   ============================================== */
.content-grid {
  display: grid;
  grid-template-columns: 2fr 1fr;
  gap: 24px;
}

.panel {
  background: var(--surface-white, #ffffff);
  border: 1px solid var(--border-light, #e5e7eb);
  border-radius: var(--radius-cards, 12px);
  padding: 24px;
  box-shadow: var(--shadow-sm, 0 1px 2px rgba(15, 23, 42, 0.06));
}

.panel-heading {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 20px;
}

.panel-heading h3 {
  font-size: 18px;
  font-weight: 600;
  color: var(--text-main, #0f172a);
  margin: 0;
}

/* ==============================================
   项目列表
   ============================================== */
.project-list {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.project-row {
  width: 100%;
  display: flex;
  align-items: center;
  gap: 16px;
  padding: 12px 16px;
  border-radius: var(--radius-buttons, 8px);
  background: transparent;
  border: none;
  cursor: pointer;
  transition: background var(--transition-fast, 150ms);
  text-align: left;
}

.project-row:hover {
  background: var(--color-slate-mist, #f8fafc);
}

.project-avatar {
  width: 40px;
  height: 40px;
  border-radius: var(--radius-buttons, 8px);
  background: #eff6ff;
  color: var(--color-corporate-blue, #1e40af);
  display: grid;
  place-items: center;
  font-weight: 600;
  font-size: 16px;
  flex-shrink: 0;
}

.project-info {
  flex: 1;
  min-width: 0;
}

.project-info strong {
  display: block;
  font-weight: 600;
  font-size: 15px;
  color: var(--text-main, #0f172a);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.project-info small {
  color: var(--color-slate, #64748b);
  font-size: 13px;
  margin-top: 2px;
  display: block;
}

.project-row time {
  color: var(--color-slate, #64748b);
  font-size: 13px;
  white-space: nowrap;
}

.row-arrow {
  color: #cbd5e1;
  transition: color var(--transition-fast, 150ms), transform var(--transition-fast, 150ms);
}

.project-row:hover .row-arrow {
  color: var(--color-corporate-blue, #1e40af);
  transform: translateX(2px);
}

/* ==============================================
   任务列表
   ============================================== */
.compact-list {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.compact-row {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 14px 12px;
  border-radius: var(--radius-buttons, 8px);
  transition: background var(--transition-fast, 150ms);
}

.compact-row:hover {
  background: var(--color-slate-mist, #f8fafc);
}

.mini-dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: var(--color-corporate-blue, #1e40af);
  flex-shrink: 0;
}

.task-info {
  flex: 1;
  min-width: 0;
}

.task-info strong {
  display: block;
  font-weight: 500;
  font-size: 14px;
  color: var(--text-main, #0f172a);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.task-info small {
  color: var(--color-slate, #64748b);
  font-size: 12px;
  margin-top: 2px;
  display: block;
}

/* ==============================================
   按钮 (全局 .button 已在 style 中定义，这里覆盖特定逻辑)
   ============================================== */
.text-btn {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  color: var(--color-corporate-blue, #1e40af);
  background: transparent;
  border: none;
  font-size: 14px;
  font-weight: 500;
  cursor: pointer;
  padding: 0;
  transition: color var(--transition-fast, 150ms);
}
.text-btn:hover {
  color: var(--color-corporate-blue-hover, #1d4ed8);
}

/* 响应式 */
@media (max-width: 1100px) {
  .metric-grid { grid-template-columns: repeat(2, 1fr); }
  .content-grid { grid-template-columns: 1fr; }
}

@media (max-width: 640px) {
  .dashboard-container { padding: 20px; }
  .metric-grid { grid-template-columns: 1fr; }
}
</style>