-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_Contract


--exec EDW_Staging.openbox.usp_load_Contract

CREATE PROCEDURE openbox.usp_load_Contract
AS

/*
-- Author: 			R Motiani
-- Date:			6-Jul-2010
-- Description: 	Populate Contract for Lloyds
-- 6-Jul-2010	RM  Created
-- 29-Apr-2014	TQ	Revised logic for RPT_OFF_CD to set LONDON etc to be LLY
*/

    SET NOCOUNT ON;
	
    DECLARE @vs_process_name VARCHAR(100) ,
        @vn_last_processed_event_id BIGINT ,
        @vn_max_event_id BIGINT ,
        @vdt_process_start_datetime DATETIME ,
        @vdt_process_end_datetime DATETIME ,
        @vn_rows_processed BIGINT ,
        @vdt_data_datetime DATETIME ,
        @vs_user_message VARCHAR(8000) ,
        @vn_error INT ,
        @vn_error_severity INT ,
        @vn_error_state INT ,
        @vs_object_name VARCHAR(50);

    SET @vn_error = 0;
    SET @vs_process_name = OBJECT_SCHEMA_NAME(@@PROCID) + '.'
        + OBJECT_NAME(@@PROCID);
    SET @vn_rows_processed = 0;
    SET @vdt_process_start_datetime = CURRENT_TIMESTAMP;

        DECLARE @vsPrintMessage NVARCHAR(2000)= '';

        BEGIN TRY

          BEGIN TRANSACTION; 

-- temp fix for dupe sub dept

            DELETE  FROM EDW_Staging.openbox.SubDepartment
            WHERE   SUB_DEPT_CD = 'LR1862170';


            TRUNCATE TABLE EDW_Staging.openbox.Contract

/**********************************************
Get Limits at the Policy Level
Grab ones with TypeOfLimitBasis='RPL' with Multiple limits
and the ones where there is just one policylimit defined
**********************************************/
;
            WITH    CTE_PolicySectionLimits
                      AS ( SELECT   lPolicySectionKey ,
                                    dLimit ,
                                    dLimitROE ,
                                    lSLLimitCcyKey ,
                                    dExcessOf ,
                                    dExposureT ,
                                    dDeductible
                           FROM     ( SELECT    lPolicySectionKey ,
                                                dLimit ,
                                                dLimitROE ,
                                                lSLLimitCcyKey ,
                                                dExcessOf ,
                                                dExposureT ,
                                                dDeductible ,
                                                ROW_NUMBER() OVER ( PARTITION BY lPolicySectionKey ORDER BY dLimit DESC ) AS RowNum
                                      FROM      SRC_LLOYDS_DB.dbo.PolicySectionLimit PSL
                                                INNER JOIN SRC_LLOYDS_DB.dbo.TypeOfLimitBasis TOL ON PSL.lSLTypeOfLimitBasisKey = TOL.lTypeOfLimitBasisKey
                                      WHERE     TOL.sCode = 'RPL'
                                    ) u
                           WHERE    RowNum = 1
                           UNION
                           SELECT   lPolicySectionKey ,
                                    dLimit ,
                                    dLimitROE ,
                                    lSLLimitCcyKey ,
                                    dExcessOf ,
                                    dExposureT ,
                                    dDeductible
                           FROM     ( SELECT    lPolicySectionKey ,
                                                dLimit ,
                                                dLimitROE ,
                                                lSLLimitCcyKey ,
                                                dExcessOf ,
                                                dExposureT ,
                                                dDeductible ,
                                                ROW_NUMBER() OVER ( PARTITION BY lPolicySectionKey ORDER BY dLimit DESC ) AS RowNum
                                      FROM      SRC_LLOYDS_DB.dbo.PolicySectionLimit PSL
                                      WHERE     NOT EXISTS ( SELECT
                                                              1
                                                             FROM
                                                              SRC_LLOYDS_DB.dbo.PolicySectionLimit PSL1
                                                              INNER JOIN SRC_LLOYDS_DB.dbo.TypeOfLimitBasis TOL1 ON PSL1.lSLTypeOfLimitBasisKey = TOL1.lTypeOfLimitBasisKey
                                                             WHERE
                                                              PSL.lPolicySectionKey = PSL1.lPolicySectionKey
                                                              AND TOL1.sCode = 'RPL' )
                                                AND bIncludeinMaxExposure = -1
                                    ) v
                           WHERE    RowNum = 1
                         )
                ----End of CTE




INSERT  INTO EDW_Staging.openbox.Contract
        ( lPolicyKey ,
          lPolicyActivityKey ,
          PolicyCode ,
          TRTY_NO ,
          EndDate ,
          PolicySource ,
          CONTRACT_NBR ,
          CONTRACT_NAME ,
          GRP_NAME ,
          UW_YR ,
          TIRS_UW_VER_NBR ,
          RENEW_SUBMSS ,
          CRTD ,
          LAST_UPDT ,
          AUTHRZD_LN_PCT ,
          EST_SGND_LN_PCT ,
          ACTL_SGND_LN ,
          ASSTD_TRTY_NBR ,
          US_COAST ,
          CLMS_PROCSS_CLM_DEPT ,
          INCL_WORKERS_COMP ,
          ACTL_REV ,
          INRNG_RI ,
          AUTO_CALC_UNERND_PREM ,
          ASSM_LIAB_CUT ,
          REV_QUAL_CNTRL ,
          ACCMD_BUS ,
          UNUSL_LOSS_LMTNS ,
          AWAC_LEAD ,
          SOB_RETRO_PCT ,
          SOB_RETRO_FAC_PCT ,
          SOB_TRTY_PCT ,
          SOB_DIRECT_PRM_PCT ,
          SOB_TOTAL_PCT ,
          AWAC_LND_REFR ,
          PSAC_NBR ,
          LIRMA_BUS ,
          LLOYDS_BOX ,
          SGND_LN_SLIP_ORD_PCT ,
          SLIP_ORDR_PCT ,
          DWNGRD_CLSE ,
          RTNG_AGNCY_TRIG ,
          TWO_WAY_TRIG ,
          THRSH ,
          TIME_PRD ,
          CDNG_COMPANY_REF ,
          CDNG_COMPANY_CONT ,
          BRKR_REF ,
          BRKR_CONT ,
          BILL_COMPANY_REF ,
          BILL_COMPANY_CONT ,
          INCEPT_DT ,
          EFF_DT ,
          EXP_DT ,
          TERMS_TRD_DT ,
          LAST_UW_AUDIT_DT ,
          MULTI_YR_FROM ,
          MULTI_YR_TO ,
          STOP_PYMNT_FLG ,
          STOP_PYMNT_TXT ,
          STOP_PYMNT_DT ,
          CANCELED_DT ,
          CANCELED_BY ,
          CANCELED_RSN ,
          ACTIVE_DT ,
          REACTIVE_DT ,
          TERM_CONTNS ,
          CANCELBLE_DAYS ,
          CANCELBLE_FREQ ,
          PNOC_BY ,
          AGG_LMT_DESC ,
          AGG_LMT_AMT ,
          AGG_LMT_PCT ,
          AGG_LMT_PCT_PREM ,
          AGG_LMT_AMT_CENT_PCT ,
          AGG_LMT_AWAC_AMT ,
          OCC_LMT_DESC ,
          OCC_LMT_AMT ,
          OCC_LMT_PCT ,
          OCC_LMT_PCT_PREM ,
          OCC_LMT_AMT_CENT_PCT ,
          OCC_LMT_AWAC_AMT ,
          ANN_AGG_DED_LMT_DESC ,
          ANN_AGG_DED_LMT_AMT ,
          ANN_AGG_DED_LMT_PCT ,
          ANN_AGG_DED_LMT_PCT_PREM ,
          ANN_AGG_DED_AMT_CENT_PCT ,
          ANN_AGG_DED_AWAC_AMT ,
          CUR_LR_CAP_LMT_DESC ,
          CUR_LR_CAP_LMT_AMT ,
          CUR_LR_CAP_LMT_PCT ,
          CUR_LR_CAP_LMT_PCT_PREM ,
          CUR_LR_AMT_CENT_PCT ,
          CUR_LR_AWAC_AMT ,
          FRNCHS_MIN_AMT ,
          FRNCHS_MAX_AMT ,
          FRNCHS_EST_AMT ,
          WRRNT_RSK_PRG ,
          WRRNT_INDSTR_LOSS ,
          LC_LOSS_RATIO_BGN_PCT ,
          LC_LOSS_RATIO_END_PCT ,
          LC_EXCSS_RT_BGN_PCT ,
          LC_EXCSS_RT_END_PCT ,
          LC_CDNG_CMP_TKBK_BEG ,
          LP_LOSS_RATIO_BEG_PCT ,
          LP_LOSS_RATIO_END ,
          LP_CDNG_CMP_TKBK_BEG_PCT ,
          XPL_DESC ,
          XPL_OCC_LMT ,
          XPL_PCT ,
          XPL_ANN_AGG ,
          ECO_DESC ,
          ECO_OCC_LMT ,
          ECO_PCT ,
          ECO_ANN_AGG ,
          INDXN_CLSE_INDX ,
          INDXN_CLSE_DT ,
          INDXN_CLSE_MRGN ,
          INDXN_CLSE_INDX_NM ,
          INDXN_CLSE_CURR ,
          INDXN_CLSE_TYPE ,
          DIV_CD ,
          DEPT_CD ,
          SUB_DEPT_CD ,
          ACCML_RSK_CD ,
          LAST_UPDT_USER_CD ,
          VAT_CD ,
          CNTRCT_PRTY_CD ,
          CTRY_CD ,
          MGA_COMPANY_CD ,
          BRKR_COMPANY_CD ,
          BILL_COMPANY_CD ,
          CEDNG_COMPANY_CD ,
          TRTY_FAC_CD ,
          ASSM_CEDED_CD ,
          PRO_RATA_XOL_CD ,
          DFND_ACT_EXPOS_CD ,
          SCHDL_COMPANY_CD ,
          TRROR_EXPOS_CD ,
          CLM_TPA_COMPANY_CD ,
          RPT_OFF_CD ,
          Y2K_EXPOS_CD ,
          EXPOS_CD ,
          NBC_EXPOS_CD ,
          EXPOS_TERR_CD ,
          CUR_UW_CD ,
          ORIG_UW_CD ,
          CNTRCT_TYP_CD ,
          CNTRCT_STATUS_CD ,
          NEW_RENW_CD ,
          PROFIT_COMM_TYP ,
          COMM_PCT ,
          MGMT_EXP_AFTR ,
          MGMT_BASE ,
          PROFIT_COMM_ADJ_FRST_DT ,
          PROFIT_COMM_ADJ_FNL_DT ,
          PROFIT_COMM_ADJ_FREQ ,
          LMT_CURR_CD ,
          SIF_OIF ,
          PLCY_SRC ,
          CNTRCT_REF ,
          LMT_EXCHANGE_RATE ,
          lAssuredContactKey ,
          lBrokerContactKey ,
          lTypeOfSectionKey ,
          lSubdivisionKey ,
          CHKSUM_DEPT_DIV_PLCY_SRC ,
          FIN_LOB ,
          DIV_NAME ,
          DEPT_NAME ,
          SUB_DEPT_NAME
        )
        SELECT  lPolicyKey = PA.lPolicyKey ,
                lPolicyActivityKey = PA.lPolicyActivityKey ,
                PolicyCode = CONVERT(VARCHAR(200), 'L'
                + CONVERT(VARCHAR, PA.lPolicyKey)) ,
                Trty_No = CASE WHEN nYearOfAccount >= 2016
                                    THEN PF.sFolderReference
                                         + RIGHT(PO.sPolicyReference, 1)
                                    WHEN PO.lPolicyKey IN ( 8956,9321,9322)
                                    THEN PF.sFolderReference
                                         + RIGHT(PO.sPolicyReference, 1)
                                    ELSE PF.sFolderReference
                               END  ,
                EndDate = COALESCE(NULLIF(CONVERT(VARCHAR(200), PA.dtVersionTo, 101),
                                          ''), '01/01/1900') ,--PA.dtversionto,
                PolicySource = 'OPENBOX' ,
                CONTRACT_NBR = CASE WHEN nYearOfAccount >= 2016
                                    THEN PF.sFolderReference
                                         + RIGHT(PO.sPolicyReference, 1)
                                         + CONVERT(VARCHAR, nYearOfAccount)
                                    WHEN PO.lPolicyKey IN ( 8956,9321,9322)
                                    THEN PF.sFolderReference
                                         + RIGHT(PO.sPolicyReference, 1)
                                         + CONVERT(VARCHAR, nYearOfAccount)
                                    ELSE PF.sFolderReference
                                         + CONVERT(VARCHAR, nYearOfAccount)
                               END ,
                CONTRACT_NAME = CONVERT(VARCHAR(200), LTRIM(RTRIM(PF.sName))) ,
                GRP_NAME = NULL ,
                UW_YR = nYearOfAccount ,
                TIRS_UW_VER_NBR = CONVERT(VARCHAR(10), COALESCE(RIGHT(( '00'
                                                              + PA.nVersion ),
                                                              3), '000')) ,
                RENEW_SUBMSS = lRenewalPolicyKey ,--get policy reference
                CRTD = COALESCE(NULLIF(CONVERT(VARCHAR(200), PA.dtVersionFrom, 101),
                                       ''), '01/01/1900') ,
                LAST_UPDT = COALESCE(NULLIF(CONVERT(VARCHAR(200), LUPD.LastUpdatedDate, 101),
                                            ''), '01/01/1900') ,
                AUTHRZD_LN_PCT = CONVERT(VARCHAR, ISNULL(PS.dWrittenLinePC, 0)) , -- tbd
                EST_SGND_LN_PCT = CONVERT(VARCHAR, PS.dActualEstimatedLinePC) , -- tbd 
                ACTL_SGND_LN = CONVERT(VARCHAR, ISNULL(PS.dActualSignedLinePC,
                                                       0)) , -- tbd msg
                ASSTD_TRTY_NBR = NULL ,
                US_COAST = NULL ,
                CLMS_PROCSS_CLM_DEPT = 'N' ,
                INCL_WORKERS_COMP = 'N' ,
                ACTL_REV = 'N' ,
                INRNG_RI = 'N' ,
                AUTO_CALC_UNERND_PREM = 'Y' ,
                ASSM_LIAB_CUT = 'N' ,
                REV_QUAL_CNTRL = 'N' ,
                ACCMD_BUS = 'N' ,
                UNUSL_LOSS_LMTNS = 'N' ,
                AWAC_LEAD = COALESCE(( Leader1.sBrokerCode + ': ' ), '')
                + Leader1.sContactReference , -- tbd assume AW is not the lead (leadcontact)
                SOB_RETRO_PCT = NULL ,
                SOB_RETRO_FAC_PCT = NULL ,
                SOB_TRTY_PCT = NULL ,
                SOB_DIRECT_PRM_PCT = NULL ,
                SOB_TOTAL_PCT = '0.000000' ,
                AWAC_LND_REFR = COALESCE(( Leader2.sBrokerCode + ': ' ), '')
                + Leader2.sContactReference ,--PF.sfolderreference ,
                PSAC_NBR = TOO.sOccupancyCode ,---PUC Code
                LIRMA_BUS = TOO.sDescription ,---PUC Description
                LLOYDS_BOX = 'Y' ,
                SGND_LN_SLIP_ORD_PCT = NULL ,
                SLIP_ORDR_PCT = NULL ,
                DWNGRD_CLSE = 'N' ,
                RTNG_AGNCY_TRIG = NULL ,
                TWO_WAY_TRIG = 'N' ,
                THRSH = NULL ,
                TIME_PRD = NULL ,
                CDNG_COMPANY_REF = COALESCE('LR'
                                            + NULLIF(LTRIM(RTRIM(COALESCE(PA.lReassuredContactKey,
                                                              PA.lOriginalInsuredContactKey))),
                                                     ''), '-9999') ,
                CDNG_COMPANY_CONT = COALESCE('LR'
                                             + NULLIF(LTRIM(RTRIM(COALESCE(PA.lReassuredContactKey,
                                                              PA.lOriginalInsuredContactKey))),
                                                      ''), '-9999') ,
                BRKR_REF = COALESCE('LR'
                                    + NULLIF(LTRIM(RTRIM(PA.lBrokerContactKey)),
                                             ''), '-9999') ,--'LR' + CONVERT(VARCHAR,PA.lBrokerContactKey),
                BRKR_CONT = COALESCE('LR'
                                     + NULLIF(LTRIM(RTRIM(PA.lBrokerLiaisonKey)),
                                              ''), '-9999') ,--'LR' + CONVERT(VARCHAR,PA.lBrokerLiaisonKey), -- tbd
                BILL_COMPANY_REF = COALESCE('LR'
                                            + NULLIF(LTRIM(RTRIM(PA.lBrokerContactKey)),
                                                     ''), '-9999') ,
                BILL_COMPANY_CONT = NULL ,
                INCEPT_DT = COALESCE(NULLIF(CONVERT(VARCHAR(200), PO.dtPeriodFrom, 101),
                                            ''), '01/01/1900') ,
                EFF_DT = COALESCE(NULLIF(CONVERT(VARCHAR(200), PO.dtPeriodFrom, 101),
                                         ''), '01/01/1900') ,
                EXP_DT = COALESCE(NULLIF(CONVERT(VARCHAR(100), PO.dtPeriodTo, 101),
                                         ''), '01/01/1900') ,
                TERMS_TRD_DT = COALESCE(NULLIF(CONVERT(VARCHAR(100), PA.dtTermsOfTrade, 101),
                                               ''), '01/01/1900') ,
                LAST_UW_AUDIT_DT = '01/01/1900' ,
                MULTI_YR_FROM = '01/01/1900' ,
                MULTI_YR_TO = '01/01/1900' ,
                STOP_PYMNT_FLG = 'N' ,
                STOP_PYMNT_TXT = NULL ,
                STOP_PYMNT_DT = '01/01/1900' ,
                CANCELED_DT = '01/01/1900' ,
                CANCELED_BY = NULL ,
                CANCELED_RSN = NULL ,
                ACTIVE_DT = '01/01/1900' ,
                REACTIVE_DT = '01/01/1900' ,
                TERM_CONTNS = 'N' , -- tbd
                CANCELBLE_DAYS = NULL ,
                CANCELBLE_FREQ = NULL ,
                PNOC_BY = NULL ,
                AGG_LMT_DESC = 'A' ,
                AGG_LMT_AMT = CONVERT(VARCHAR, ISNULL(PS.dLimit, 0)) ,---AWAC amount
                AGG_LMT_PCT = '0' ,
                AGG_LMT_PCT_PREM = NULL ,
                AGG_LMT_AMT_CENT_PCT = CONVERT(VARCHAR, ISNULL(PS.dLimit, 0)) ,---Total Limit Amount
                AGG_LMT_AWAC_AMT = CONVERT(VARCHAR, ISNULL(PS.dExposureT, 0)) ,
                OCC_LMT_DESC = 'A' ,
                OCC_LMT_AMT = CONVERT(VARCHAR, ISNULL(PS.dOccurrenceLimit, 0)) ,
                OCC_LMT_PCT = NULL ,
                OCC_LMT_PCT_PREM = NULL ,
                OCC_LMT_AMT_CENT_PCT = CONVERT(VARCHAR, ISNULL(PS.dOccurrenceLimit,
                                                              0)) ,
                OCC_LMT_AWAC_AMT = CONVERT(VARCHAR, ISNULL(PS.dOccurrenceLimit,
                                                           0)) ,
                ANN_AGG_DED_LMT_DESC = NULL ,
                ANN_AGG_DED_LMT_AMT = CONVERT(VARCHAR, ISNULL(PS.dDeductible,
                                                              0)) ,---deductible
                ANN_AGG_DED_LMT_PCT = NULL ,
                ANN_AGG_DED_LMT_PCT_PREM = NULL ,
                ANN_AGG_DED_AMT_CENT_PCT = CONVERT(VARCHAR, ISNULL(PS.dDeductible,
                                                              0)) ,---deductible,
                ANN_AGG_DED_AWAC_AMT = CONVERT(VARCHAR, ISNULL(PS.dDeductible,
                                                              0)) ,---deductible
                CUR_LR_CAP_LMT_DESC = NULL ,
                CUR_LR_CAP_LMT_AMT = CONVERT(VARCHAR, ISNULL(PS.dExcessOf, 0)) ,---deductible,
                CUR_LR_CAP_LMT_PCT = NULL ,
                CUR_LR_CAP_LMT_PCT_PREM = NULL ,
                CUR_LR_AMT_CENT_PCT = CONVERT(VARCHAR, ISNULL(PS.dExcessOf, 0)) ,---deductible,,
                CUR_LR_AWAC_AMT = CONVERT(VARCHAR, ISNULL(PS.dExcessOf, 0)) ,---deductible,,
                FRNCHS_MIN_AMT = NULL ,
                FRNCHS_MAX_AMT = NULL ,
                FRNCHS_EST_AMT = NULL ,
                WRRNT_RSK_PRG = NULL ,
                WRRNT_INDSTR_LOSS = NULL ,
                LC_LOSS_RATIO_BGN_PCT = NULL ,
                LC_LOSS_RATIO_END_PCT = NULL ,
                LC_EXCSS_RT_BGN_PCT = NULL ,
                LC_EXCSS_RT_END_PCT = NULL ,
                LC_CDNG_CMP_TKBK_BEG = NULL ,
                LP_LOSS_RATIO_BEG_PCT = NULL ,
                LP_LOSS_RATIO_END = NULL ,
                LP_CDNG_CMP_TKBK_BEG_PCT = NULL ,
                XPL_DESC = NULL ,
                XPL_OCC_LMT = NULL ,
                XPL_PCT = NULL ,
                XPL_ANN_AGG = NULL ,
                ECO_DESC = NULL ,
                ECO_OCC_LMT = NULL ,
                ECO_PCT = NULL ,
                ECO_ANN_AGG = NULL ,
                INDXN_CLSE_INDX = NULL ,
                INDXN_CLSE_DT = '1/1/1900' ,
                INDXN_CLSE_MRGN = NULL ,
                INDXN_CLSE_INDX_NM = NULL ,
                INDXN_CLSE_CURR = NULL ,
                INDXN_CLSE_TYPE = NULL ,
                DIV_CD = COALESCE(NULLIF(LTRIM(RTRIM(TR.DIV_CD)), ''), '-9999') ,--check
                DEPT_CD = COALESCE(NULLIF(LTRIM(RTRIM(SD.DEPT_CD)), ''),
                                   '-9999') ,--,PA.lActivitySubDivisionKey,--check
                SUB_DEPT_CD = COALESCE(NULLIF(LTRIM(RTRIM(TOS.SUB_DEPT_CD)),
                                              ''), '-9999') ,--,ISNULL(PS.lTypeOfSectionKey,0),--check
                ACCML_RSK_CD = '-9999' ,
                LAST_UPDT_USER_CD = '-9999' , -- TBD lupduser.sSecurityUserName
                VAT_CD = '-9999' ,
                CNTRCT_PRTY_CD = '-9999' ,
                CTRY_CD = COALESCE(NULLIF(LTRIM(RTRIM(DC.CountryCode)), ''),
                                   '-9999') ,
                MGA_COMPANY_CD = '-9999' ,
                BRKR_COMPANY_CD = COALESCE('LR'
                                           + NULLIF(LTRIM(RTRIM(PA.lBrokerContactKey)),
                                                    ''), '-9999') ,--PA.lBrokerContactKey,
                BILL_COMPANY_CD = COALESCE('LR'
                                           + NULLIF(LTRIM(RTRIM(PA.lBrokerContactKey)),
                                                    ''), '-9999') ,
                CEDNG_COMPANY_CD = COALESCE('LR'
                                            + NULLIF(LTRIM(RTRIM(COALESCE(PA.lReassuredContactKey,
                                                              PA.lOriginalInsuredContactKey))),
                                                     ''), '-9999') ,
                TRTY_FAC_CD = CASE WHEN MOP.TRTY_TYPE_NAME LIKE '%FAC%'
                                   THEN 'F'
                                   ELSE 'T'
                              END ,
                ASSM_CEDED_CD = CONVERT(VARCHAR(1), 'A') ,
                PRO_RATA_XOL_CD = CASE WHEN MOP.TRTY_TYPE_CD = 'RXL' THEN 'X'
                                       ELSE 'P'
                                  END , -- client MOP - X or P
                DFND_ACT_EXPOS_CD = '-9999' ,
                SCHDL_COMPANY_CD = '-9999' ,
                TRROR_EXPOS_CD = '-9999' , -- TBD
                CLM_TPA_COMPANY_CD = '-9999' , -- ps.sNameofTPA
--RPT_OFF_CD					= COALESCE(NULLIF(LTRIM(RTRIM(TOF.RPT_OFF_CD)),''),'-9999'),
                RPT_OFF_CD = CASE WHEN COALESCE(NULLIF(LTRIM(RTRIM(TOF.RPT_OFF_CD)),
                                                       ''), '-9999') IN (
                                       'LONDON', 'LONDONRI', 'DUBLIN',
                                       'DUBLINRI' ) THEN 'LLY'
                                  ELSE COALESCE(NULLIF(LTRIM(RTRIM(TOF.RPT_OFF_CD)),
                                                       ''), '-9999')
                             END ,
                Y2K_EXPOS_CD = '-9999' ,
                EXPOS_CD = COALESCE(NULLIF(LTRIM(RTRIM(EC.CountryCode)), ''),
                                    '-9999') ,--PS.lTypeOfGeographicAreaKey, ---seems to be country of exposure---ps.lTypeofExposureKey, -- give samples of this in tirs
                NBC_EXPOS_CD = '-9999' ,
                EXPOS_TERR_CD = '-9999' , -- TBD
                CUR_UW_CD = COALESCE('LR'
                                     + NULLIF(LTRIM(RTRIM(PA.lUnderwriterContactKey)),
                                              ''), '-9999') ,--PA.lUnderwriterContactKey ,
                ORIG_UW_CD = COALESCE('LR'
                                      + NULLIF(LTRIM(RTRIM(PA.lUnderwriterContactKey)),
                                               ''), '-9999') ,
                CNTRCT_TYP_CD = CASE WHEN MOP.TRTY_TYPE_NAME LIKE '%FAC%'
                                     THEN 'F'
                                     ELSE 'T'
                                END , -- F or T
                CNTRCT_STATUS_CD = COALESCE('LR'
                                            + NULLIF(LTRIM(RTRIM(ESM.lEntityStateMemberKey)),
                                                     ''), '-9999') ,---CONVERT(VARCHAR(10),ESM.lEntitystatememberKey),
                NEW_RENW_CD = CONVERT(VARCHAR(20), CASE WHEN bRenewalCreated = -1
                                                        THEN 'R'
                                                        ELSE 'N'
                                                   END) ,
                PROFIT_COMM_TYP = NULL ,
                COMM_PCT = CONVERT(VARCHAR, ISNULL(COMMPCT.Commission_Percent,
                                                   0)) ,
                MGMT_EXP_AFTR = NULL ,
                MGMT_BASE = NULL ,
                PROFIT_COMM_ADJ_FRST_DT = NULL ,
                PROFIT_COMM_ADJ_FNL_DT = NULL ,
                PROFIT_COMM_ADJ_FREQ = NULL ,
                LMT_CURR_CD = COALESCE(NULLIF(LTRIM(RTRIM(LCURR.OrigCurrencyCode)),
                                              ''), '-9999') ,
                SIF_OIF = 'Uncoded' ,
                PLCY_SRC = 'OPENBOX' ,
                CNTRCT_REF = sPolicyReference ,
                LMT_EXCHANGE_RATE = CONVERT(VARCHAR, PS.dLimitROE) ,
                lAssuredContactKey = COALESCE(PA.lReassuredContactKey,
                                              PA.lOriginalInsuredContactKey, 0) ,
                lBrokerContactKey = ISNULL(PA.lBrokerContactKey, 0) ,
                lTypeOfSectionKey = ISNULL(PS.lTypeOfSectionKey, 0) ,
                lSubdivisionKey = ISNULL(PA.lActivitySubDivisionKey, 0) ,
                CHKSUM_DEPT_DIV_PLCY_SRC = CHECKSUM(RPT_OFF_NAME, DEPT_NAME,
                                                    DIV_NAME, 'OPENBOX') ,
                FIN_LOB = CASE WHEN DEPT_NAME = 'Property Cat' THEN 'INRC'
                               ELSE 'INRI'
                          END ,
                DIV_NAME = COALESCE(NULLIF(LTRIM(RTRIM(TR.DIV_NAME)), ''),
                                    'Uncoded') ,
                DEPT_NAME = COALESCE(NULLIF(LTRIM(RTRIM(SD.DEPT_NAME)), ''),
                                     'Uncoded') ,
                SUB_DEPT_NAME = COALESCE(NULLIF(LTRIM(RTRIM(TOS.SUB_DEPT_NAME)),
                                                ''), 'Uncoded')
        FROM    SRC_LLOYDS_DB.dbo.PolicyFolder PF
                INNER JOIN SRC_LLOYDS_DB.dbo.Policy PO ON PF.lPolicyFolderKey = PO.lPolicyFolderKey
                INNER JOIN SRC_LLOYDS_DB.dbo.PolicyActivity PA ON PO.lActivePolicyActivityKey = PA.lPolicyActivityKey

--LKPS--This has to be inner join to segregate Assumed and Direct policies
---to get contract status
                INNER JOIN SRC_LLOYDS_DB.dbo.EntityInstanceStates EIS ON EIS.lInstanceKey = PO.lActivePolicyActivityKey
                INNER JOIN SRC_LLOYDS_DB.dbo.EntitystateMembers ESM ON ESM.lEntityStateMemberKey = EIS.lEntityStateMemberKey

                INNER JOIN EDW_Staging.openbox.Division TR ON PA.lTypeOfReportingLayerKey = TR.lTypeofReportingLayerKey
                LEFT JOIN ( SELECT  lPolicyActivityKey ,
                                    lTypeOfSectionKey ,
                                    lTypeOfGeographicAreaKey ,
                                    lPSTypeOfPeriodKey AS lTypeOfPeriodKey ,
                                    lPSLimitCcyKey ,
                                    lTypeOfCoverageKey ,
                                    ROW_NUMBER() OVER ( PARTITION BY lPolicyActivityKey ORDER BY nSequence ASC ) AS SectionRowNum ,
                                    dActualEstimatedLinePC ,
                                    dActualSignedLinePC ,
                                    dWrittenLinePC ,
                                    dOccurrenceLimit ,
                                    dAggregateLimit ,
                                    lTypeofExposureKey ,
                                    CPSL.dLimit ,
                                    CPSL.lSLLimitCcyKey ,
                                    CPSL.dExcessOf ,
                                    CPSL.dExposureT ,
                                    CPSL.dDeductible ,
                                    CPSL.dLimitROE
                            FROM   SRC_LLOYDS_DB.dbo.PolicySection PS
                                    LEFT JOIN CTE_PolicySectionLimits CPSL ON CPSL.lPolicySectionKey = PS.lPolicySectionKey
                          ) PS ON PA.lPolicyActivityKey = PS.lPolicyActivityKey
                LEFT JOIN EDW_Staging.openbox.ReportingOffice TOF ON PA.lTypeOfOffice = TOF.lTypeofOfficeKey
                LEFT JOIN EDW_Staging.openbox.DepartmentDivision SD ON PA.lActivitySubDivisionKey = SD.lSubDivisionKey
                                                              AND PA.lTypeOfReportingLayerKey = SD.lTypeOfReportingLayerKey
                LEFT JOIN EDW_Staging.openbox.SubDepartment TOS ON PS.lTypeOfSectionKey = TOS.lTypeofSectionKey
                                                              AND PA.lActivitySubDivisionKey = TOS.lSubDivisionkey
                LEFT JOIN EDW_Staging.openbox.DomicileCountry EC ON PS.lTypeOfGeographicAreaKey = EC.lCountryKey
                LEFT JOIN EDW_Staging.openbox.DomicileCountry DC ON PA.lDomicileOfReassuredKey = DC.lCountryKey
                LEFT JOIN EDW_Staging.openbox.TreatyType MOP ON PA.lTypeOfClientMOPKey = MOP.lClientMOPKey
                LEFT JOIN EDW_Staging.openbox.OriginalCurrency LCURR ON PS.lSLLimitCcyKey = LCURR.lCurrencyKey
                LEFT JOIN SRC_LLOYDS_DB.dbo.TypeOfOccupancy TOO ON PA.lTypeOfOccupancyKey = TOO.lTypeOfOccupancyKey
                LEFT JOIN SRC_LLOYDS_DB.dbo.Contact Leader1 ON PA.lLeaderContactKey = Leader1.lContactKey
                LEFT JOIN SRC_LLOYDS_DB.dbo.Contact Leader2 ON PA.lLeader2ContactKey = Leader2.lContactKey
                LEFT JOIN ( SELECT  CONVERT(VARCHAR(200), b.dtDateAmended, 101) AS LastUpdatedDate ,
                                    ISNULL(c.sFullName, sName) AS sSecurityUserName ,
                                    PA.lPolicyActivityKey ,
                                    ROW_NUMBER() OVER ( PARTITION BY PA.lPolicyActivityKey ORDER BY b.dtDateAmended DESC ) AS RowNum
                            FROM    SRC_LLOYDS_DB.dbo.AuditRows a
                                    INNER JOIN SRC_LLOYDS_DB.dbo.AuditHeader b ON a.lAuditHeaderKey = b.lAuditHeaderKey
                                    LEFT JOIN SRC_LLOYDS_DB.dbo.vSecurityUsers c ON c.lSecurityUserKey = b.lSecurityUserKey
                                    INNER JOIN SRC_LLOYDS_DB.dbo.PolicyActivity PA ON PA.lPolicyActivityKey = a.lAuditObjectInstanceKey
                            WHERE   1 = 1
                                    AND a.lAuditObjectKey = ( SELECT
                                                              lEntityKey
                                                              FROM
                                                              SRC_LLOYDS_DB.dbo.Entity
                                                              WHERE
                                                              sTable = 'PolicyActivity'
                                                            ) --614
                                    AND b.nAuditObject = 1 -- LEAVE HARDCODED TO 1 WHICH IS TABLE, WE ALSO AUDIT METADATA CHANGE WHICH YOU WILL NOT BE CONCERNED WITH
                          ) LUPD ON PA.lPolicyActivityKey = LUPD.lPolicyActivityKey
                LEFT JOIN ( SELECT  PF.lPolicyFolderKey ,
                                    CONVERT(VARCHAR(100), SUM(ISNULL(dDeductionPC,
                                                              0))) AS Commission_Percent
                            FROM    SRC_LLOYDS_DB.dbo.PolicyFolder PF
                                    LEFT JOIN SRC_LLOYDS_DB.dbo.PolicyDeduction PD ON PD.lPolicyFolderKey = PF.lPolicyFolderKey
                                    LEFT JOIN SRC_LLOYDS_DB.dbo.TypeofDeduction TD ON TD.lTypeOfDeductionkey = PD.lTypeOfDeductionKey
                            WHERE   1 = 1
                                    AND PF.lActivePolicyActivityKey = PD.lPolicyActivityKey -- For latest Version, no double Counting   
                                    AND PF.lActivePolicyKey = PD.lPolicyKey -- For latest Year of Account
                                    AND TD.sDeduction LIKE '%Commission%'
                            GROUP BY
                                    PF.lPolicyFolderKey
                          ) COMMPCT ON PF.lPolicyFolderKey = COMMPCT.lPolicyFolderKey
        WHERE   EIS.lEntityKey = 611
                AND ( SectionRowNum = 1
                      OR SectionRowNum IS NULL
                    )
--AND TR.lTypeOfProductGroupKey = 3--ONLY Assumed---not required as joined to Division which pulls only TIRS
                AND ( LUPD.RowNum = 1
                      OR LUPD.RowNum IS NULL
                    );
/**********************
Update CONTRACT_NAME where folder name not provided. This is required by Kalido
**********************/
            UPDATE  CNTRCT
            SET     CONTRACT_NAME = ISNULL(C.sContactReference, 'Unknown')
            FROM    EDW_Staging.openbox.Contract CNTRCT
                    LEFT JOIN SRC_LLOYDS_DB.dbo.Contact C ON C.lCountryKey = CNTRCT.lAssuredContactKey
            WHERE   CONTRACT_NAME IS NULL;

            UPDATE  STG
            SET     T2_CD = CLASS.T2Code ,
                    T9_CD = CLASS.T9Code
            FROM    EDW_Staging.openbox.Contract STG
                    JOIN SRC_LLOYDS_DB.lkp.LOOKUP_PMD_CLASS CLASS ON STG.DIV_NAME = CLASS.ProductGroupName
                                                              AND STG.DEPT_NAME = CLASS.ProductDepartmentName
                                                              AND STG.SUB_DEPT_NAME = CLASS.SectionName; 
 
/*****************************
UPDATE ACTIVE_DT
*****************************/

            UPDATE  STG
            SET     ACTIVE_DT = COALESCE(NULLIF(CONVERT(VARCHAR(200), PACT.ActiveDate, 101),
                                                ''), '01/01/1900')
            FROM    EDW_Staging.openbox.Contract STG
                    JOIN ( SELECT   p.lPolicyKey ,
                                    CAST(CONVERT(VARCHAR, MIN(ast.dtTransition), 101) AS DATE) AS ActiveDate
                           FROM     SRC_LLOYDS_DB.dbo.PolicySection PS
                                    JOIN SRC_LLOYDS_DB.dbo.Policy p ON PS.lPolicyKey = p.lPolicyKey
                                    INNER JOIN SRC_LLOYDS_DB.dbo.AuditStateTransitions ast ON ast.lEntityKey = 614
                                                              AND ast.lInstanceKey = PS.lPolicySectionKey
                                    INNER JOIN SRC_LLOYDS_DB.dbo.EntitystateMembers esm ON esm.lEntityStateMemberKey = ast.lEntityStateMemberKey
                           WHERE    esm.sEntityStateMember = 'Written'
                           GROUP BY p.lPolicyKey
                         ) PACT ON STG.lPolicyKey = PACT.lPolicyKey;

/*****************************
UPDATE CONTRACT_NBR for policies below. Append letter suffix to contract_nbr when NOT 'A'
*****************************/

            UPDATE  llyds
            SET     CONTRACT_NBR = CASE WHEN RIGHT(CNTRCT_REF, 1) != 'A'
                                        THEN CONTRACT_NBR + RIGHT(CNTRCT_REF,
                                                              1)
                                        ELSE CONTRACT_NBR
                                   END
            FROM    EDW_Staging.openbox.Contract llyds
            WHERE   CNTRCT_REF IN ( 'P06672H15A', 'P06672H15B', 'P06791E15A',
                                    'P06791E15B', 'P06791E15C'
									--,'P06915V15A','P06915V15B', 'P06915V15C' 
									)
                    AND RIGHT(CONTRACT_NBR, 1) = '5';


		/*Gather info for etl_controller*/
			
        SET @vn_rows_processed = ROWCOUNT_BIG();
        SET @vn_last_processed_event_id = SCOPE_IDENTITY();
        SET @vdt_process_end_datetime = CURRENT_TIMESTAMP;
        SELECT  @vn_max_event_id = ISNULL(@vn_last_processed_event_id,
                                          @vn_max_event_id);
                                         
        SELECT  @vdt_data_datetime = ( SELECT   sql_date
                                       FROM     ETL.dbo.day
                                       WHERE    today = 1
                                     );    

		/*Update etl_controller:*/
                       
        EXEC ETL.dbo.update_etl_controller @ps_process_name = @vs_process_name,
            @pn_rows_processed = @vn_rows_processed,
            @pdt_data_datetime = @vdt_data_datetime,
            @pdt_process_start_datetime = @vdt_process_start_datetime,
            @pdt_process_end_datetime = @vdt_process_end_datetime,
            @pn_error_number = @vn_error, @ps_comment = NULL,
            @pn_max_processed_event_id = @vn_max_event_id;						
						
        COMMIT TRANSACTION; 

    END TRY

    BEGIN CATCH
        
        IF @@TRANCOUNT > 0
            BEGIN
                ROLLBACK TRANSACTION;
            END;

        SET @vdt_process_end_datetime = CURRENT_TIMESTAMP;

        SET @vs_user_message = 'Error: Loading table_name between '
            + CAST(@vn_last_processed_event_id + 1 AS VARCHAR) + ' and '
            + CAST(@vn_max_event_id AS VARCHAR) + '.';

		/*Update etl_controller:*/

        EXEC ETL.dbo.update_etl_controller @ps_process_name = @vs_process_name,
            @pn_rows_processed = @vn_rows_processed,
            @pdt_process_start_datetime = @vdt_process_start_datetime,
            @pdt_data_datetime = @vdt_data_datetime,
            @pdt_process_end_datetime = @vdt_process_end_datetime,
            @pn_error_number = @vn_error, @ps_comment = @vs_user_message,
            @pn_max_processed_event_id = @vn_max_event_id;
            
		/*Log error in error_log table */

        EXEC ETL.dbo.insert_error_log @process_name = @vs_process_name,
            @object_name = @vs_object_name, @user_message = @vs_user_message,
            @status = 0, @remedy = 'Contact EDW team';

		/*Raise error to SQL Agent*/

        SET @vs_user_message = ERROR_MESSAGE();
        SET @vn_error_severity = ERROR_SEVERITY();
        SET @vn_error_state = ERROR_STATE();

        RAISERROR ( @vs_user_message, @vn_error_severity, @vn_error_state );

    END CATCH;	


