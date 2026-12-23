# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Organizations::Billing', type: :request do
  include ActiveSupport::Testing::TimeHelpers
  let(:person) { create(:person) }
  let(:organization) { create(:organization) }
  let!(:teammate) do
    create(
      :company_teammate,
      :assigned_employee,
      person: person,
      organization: organization,
      can_manage_billing: can_manage_billing
    )
  end
  let(:can_manage_billing) { false }

  before do
    sign_in_as_teammate_for_request(person, organization)
  end

  describe 'GET /organizations/:organization_id/billing' do
    context 'when the teammate lacks manage billing' do
      let(:billing_manager_person) { create(:person, first_name: 'Pat', preferred_name: 'Pat') }
      let!(:billing_manager) do
        create(
          :company_teammate,
          :assigned_employee,
          person: billing_manager_person,
          organization: organization,
          can_manage_billing: true
        )
      end

      it 'shows the access banner with casual names and Value link' do
        get organization_billing_path(organization)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Billing')
        expect(response.body).to include('billingPageHelp')
        expect(response.body).to include('OG is committed to bringing value')
        expect(response.body).to include(organization_value_path(organization))
        expect(response.body).to include('OG Value page')
        expect(response.body).to include('Billing can be managed by')
        expect(response.body).to include(billing_manager_person.casual_name)
        expect(response.body).not_to include('Payment cadence')
        expect(response.body).not_to include('Invoices')
        expect(response.body).not_to include('stub_pay')
      end
    end

    context 'when the teammate can manage billing' do
      let(:can_manage_billing) { true }

      it 'shows the billing splash for this period with cadence locked for non-impersonators' do
        get organization_billing_path(organization)

        expect(response).to have_http_status(:success)
        expect(response.body).to match(/Likely OG cost for this period|Paid for this period/)
        expect(response.body).to match(/Value delivered this period so far|Value delivered this period/)
        expect(response.body).to match(/Estimated savings|Savings vs delivery/)
        expect(response.body).to include('Clarity leads to both personal and team growth.')
        expect(response.body).not_to include('qbr-snapshot')
        expect(response.body).not_to include('Priced from lookback')
        expect(response.body).to include('Invoices')
        expect(response.body).to include('Future')
        expect(response.body).to include('Teammates')
        expect(response.body).to include('Value / teammate / mo')
        expect(response.body).to include('Cost / teammate / mo')
        expect(response.body).to include('billing_invoices/upcoming/')
        expect(response.body).to include('billing-invoice-row--current')
        expect(response.body).to include('billing-invoice-current-marker')
        expect(response.body).to include('bi-star-fill')
        expect(response.body).to include('Current period')
        expect(response.body).to include('Payment cadence')
        expect(response.body).to include('Quarterly (5% discount)')
        expect(response.body).to include('Semi-annually (10% discount)')
        expect(response.body).to include('only an impersonating admin can change it')
        expect(response.body).to include('disabled')
        expect(response.body).not_to include('Closed invoices')
        expect(response.body).not_to include('Upcoming PEPM')
        expect(response.body).not_to include("you'll likely pay")
        expect(response.body).not_to include('stub_pay')
        expect(response.body).to include(organization_value_path(organization))
        expect(response.body).not_to include('Billing can be managed by')
        expect(response.body).not_to include('Create historical billing snapshots')
      end

      it 'shows the one-time historical snapshot button when value exists without invoices' do
        allow(Organizations::Billing::ValueBasedPepm).to receive(:new).and_return(
          instance_double(
            Organizations::Billing::ValueBasedPepm,
            call: {
              total_value: 40.0,
              week_count: 13,
              teammate_count: 1,
              per_employee_week: 1.0,
              per_employee_month: 5.0,
              range_begin: 90.days.ago.to_date,
              range_end: Date.current
            }
          )
        )

        get organization_billing_path(organization)

        expect(response.body).to include('Create historical billing snapshots')
        expect(response.body).to include('no historical billing snapshots yet')
      end

      it 'shows locked splash numbers and open invoice after calculation day' do
        due_on = Date.new(2026, 12, 1)
        calculation_on = due_on - 1.week
        OrganizationBillingSetting.for_organization!(organization).update!(
          cadence: 'monthly',
          next_payment_due_on: due_on
        )
        allow(Organizations::Billing::ValueBasedPepm).to receive(:new).and_return(
          instance_double(
            Organizations::Billing::ValueBasedPepm,
            call: {
              total_value: 40.0,
              week_count: 13,
              teammate_count: 1,
              per_employee_week: 1.0,
              per_employee_month: 5.0,
              range_begin: calculation_on - 90.days,
              range_end: calculation_on
            }
          )
        )
        Organizations::Billing::LockPepm.call(
          organization: organization,
          due_on: due_on,
          as_of: calculation_on
        )

        travel_to(calculation_on + 1.day) { get organization_billing_path(organization) }

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Paid for this period')
        expect(response.body).to include('Due')
        expect(response.body).to include('Future')
        expect(response.body).to include('Invoices')
        expect(organization.billing_invoices.open_invoices.count).to eq(1)
        expect(response.body).not_to include('qbr-snapshot')
        expect(response.body).not_to include('Create historical billing snapshots')
      end
    end
  end

  describe 'POST /organizations/:organization_id/billing/backfill_snapshots' do
    let(:can_manage_billing) { true }

    before do
      OrganizationBillingSetting.for_organization!(organization).update!(
        cadence: 'monthly',
        next_payment_due_on: Date.new(2026, 12, 1)
      )
      allow(Organizations::Billing::ValueBasedPepm).to receive(:new).and_return(
        instance_double(
          Organizations::Billing::ValueBasedPepm,
          call: {
            total_value: 30.0,
            week_count: 13,
            teammate_count: 1,
            per_employee_week: 1.0,
            per_employee_month: 4.3,
            range_begin: Date.new(2026, 8, 1),
            range_end: Date.new(2026, 11, 14)
          }
        )
      )
    end

    it 'creates historical open invoices' do
      expect {
        post backfill_snapshots_organization_billing_path(organization)
      }.to change { organization.billing_invoices.open_invoices.count }.by(6)

      expect(response).to redirect_to(organization_billing_path(organization))
      follow_redirect!
      expect(response.body).to include('Created 6 historical billing snapshots')
      expect(response.body).not_to include('Create historical billing snapshots')
      expect(response.body).not_to include('No open invoices yet')
      expect(response.body).to include(
        organization_billing_invoice_path(organization, organization.billing_invoices.open_invoices.first)
      )
    end
  end



  describe 'PATCH /organizations/:organization_id/billing/update_cadence' do
    context 'when the teammate can manage billing' do
      let(:can_manage_billing) { true }

      it 'rejects cadence updates when not impersonating' do
        OrganizationBillingSetting.for_organization!(organization)

        patch update_cadence_organization_billing_path(organization),
              params: { organization_billing_setting: { cadence: 'monthly' } }

        expect(response).to redirect_to(organization_billing_path(organization))
        expect(flash[:alert]).to include('impersonating')
        expect(OrganizationBillingSetting.find_by!(organization: organization).cadence).to eq('quarterly')
      end

      context 'when impersonating' do
        before do
          allow_any_instance_of(ApplicationController).to receive(:impersonating?).and_return(true)
        end

        it 'updates cadence' do
          patch update_cadence_organization_billing_path(organization),
                params: { organization_billing_setting: { cadence: 'monthly' } }

          expect(response).to redirect_to(organization_billing_path(organization))
          expect(OrganizationBillingSetting.find_by!(organization: organization).cadence).to eq('monthly')
        end
      end
    end

    context 'when the teammate lacks manage billing' do
      it 'forbids cadence updates' do
        patch update_cadence_organization_billing_path(organization),
              params: { organization_billing_setting: { cadence: 'quarterly' } }

        expect(response).to have_http_status(:redirect)
        expect(OrganizationBillingSetting.find_by(organization: organization)).to be_nil
      end
    end
  end

end
