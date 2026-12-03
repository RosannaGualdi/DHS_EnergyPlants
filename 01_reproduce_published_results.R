# No downloads, no automatic package installation, no matching changes.
# Run in a clean R session from Final_Code.Rproj after 00_check_environment.R.
local({
 source('00_check_environment.R',local=TRUE,encoding='UTF-8')
 source('replication/config.R',local=TRUE,encoding='UTF-8');cfg<-replication_config
 source(cfg$validator,local=TRUE,encoding='UTF-8')
 output_root<-getOption('publication.output_root',cfg$output_root)
 dir.create(output_root,recursive=TRUE,showWarnings=FALSE)
 run_dir<-tempfile(paste0('run_',format(Sys.time(),'%Y%m%d_%H%M%S'),'_'),tmpdir=output_root)
 dir.create(run_dir);cat('Outputs: ',normalizePath(run_dir,winslash='/'),'\n',sep='')
 old_options<-options();on.exit(options(old_options),add=TRUE)
 result<-tryCatch({
  summaries<-list()
  for(k in 1:3){
   src<-file.path(cfg$source_root,paste0('k',k));dest<-file.path(run_dir,paste0('k',k));dir.create(dest)
   options(plant_pipeline.config=list(input_dir=src,expected_plants=cfg$expected_plants[k],window_years=8L),plant_pipeline.output_dir=dest)
   source(cfg$estimator,local=new.env(parent=globalenv()),encoding='UTF-8')
   actual<-readRDS(file.path(dest,'analysis.rds'));reference<-readRDS(file.path(src,'did/analysis.rds'))
   check_regression(actual,reference,cfg$tolerance)
   d<-data.table::fread(file.path(dest,'area_wave_dataset.csv'))
   stopifnot(data.table::uniqueN(d$case_id)==cfg$expected_plants[k],data.table::uniqueN(d$country)==cfg$expected_countries[k],all(d$n_valid>=k))
   ss<-as.data.frame(actual$summary);ss$minimum_clusters<-k;summaries[[k]]<-ss
  }
  all<-do.call(rbind,summaries)
  main<-subset(all,minimum_clusters==1 & model=='linear_common' & inference=='component')
  stopifnot(nrow(main)==1,abs(main$att_pp-cfg$expected_main_att_pp)<cfg$tolerance)
  write.csv(all,file.path(run_dir,'all_model_checks.csv'),row.names=FALSE)
  reported<-subset(all,model=='linear_common' & inference=='component')
  write.csv(reported,file.path(run_dir,'reported_results.csv'),row.names=FALSE)
  capture.output(sessionInfo(),file=file.path(run_dir,'sessionInfo.txt'))
  write.csv(as.data.frame(sf::sf_extSoftVersion()),file.path(run_dir,'spatial_library_versions.csv'))
  source('00_check_environment.R',local=TRUE,encoding='UTF-8')
  writeLines('PASS: numerical reproduction of all archived model summaries; main remains -3.02186634 pp. Raw-data reconstruction not tested.',file.path(run_dir,'COMPLETE.txt'))
  print(reported);invisible(run_dir)
 },error=function(e){writeLines(conditionMessage(e),file.path(run_dir,'FAILED.txt'));stop(e)})
})
